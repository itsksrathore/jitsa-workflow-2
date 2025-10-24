import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.38.4";
const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type'
};
serve(async (req)=>{
  if (req.method === 'OPTIONS') {
    return new Response(null, {
      headers: corsHeaders
    });
  }
  try {
    const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
    const supabaseKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
    const supabase = createClient(supabaseUrl, supabaseKey);
    const authHeader = req.headers.get('Authorization');
    const token = authHeader?.replace('Bearer ', '');
    const { data: { user }, error: authError } = await supabase.auth.getUser(token);
    if (authError || !user) {
      return new Response(JSON.stringify({
        error: 'Unauthorized'
      }), {
        status: 401,
        headers: {
          ...corsHeaders,
          'Content-Type': 'application/json'
        }
      });
    }
    const { message, conversationId, messages } = await req.json();
    // Load existing conversation history if conversationId provided
    let conversationHistory = Array.isArray(messages) ? messages : [];
    if (conversationId && conversationHistory.length === 0) {
      const { data: existingMessages } = await supabase.from('ai_messages').select('role, content').eq('conversation_id', conversationId).order('created_at', {
        ascending: true
      }).limit(50); // Last 50 messages for context
      if (existingMessages && existingMessages.length > 0) {
        conversationHistory = existingMessages;
      }
    }
    // Build comprehensive context from user's data
    // Fetch projects - using created_by (correct column name per schema)
    let projectsData = await supabase.from('projects').select('*').eq('created_by', user.id).order('created_at', {
      ascending: false
    });
    const projectIds = projectsData.data?.map((p)=>p.id) || [];
    // Fetch all user data - Service role bypasses RLS so we can get all editors/clients
    const [profileData, editorsData, clientsData, paymentsData, invoicesData, versionsData, feedbackData] = await Promise.all([
      supabase.from('profiles').select('*').eq('id', user.id).single(),
      supabase.from('editors').select('*').order('created_at', {
        ascending: false
      }),
      supabase.from('clients').select('*').order('created_at', {
        ascending: false
      }),
      supabase.from('payments').select('*').or(`payer_id.eq.${user.id},recipient_id.eq.${user.id}`).order('created_at', {
        ascending: false
      }).limit(10),
      supabase.from('invoices').select('*').eq('creator_id', user.id).order('created_at', {
        ascending: false
      }).limit(10),
      supabase.from('video_versions').select('*, projects(title)').in('project_id', projectIds).order('created_at', {
        ascending: false
      }).limit(20),
      supabase.from('video_feedback').select('*, video_versions(version_number)').order('created_at', {
        ascending: false
      }).limit(20) // ✅ FIXED: video_feedback not feedback
    ]);
    // Build detailed project context
    const recentProjects = projectsData.data?.slice(0, 10).map((p)=>`- ${p.title || p.name || 'Untitled'} (Status: ${p.status}, Client: ${p.clients?.full_name || p.clients?.name || 'N/A'}, Editor: ${p.editors?.full_name || p.editors?.name || 'N/A'}, Deadline: ${p.deadline || 'Not set'})`).join('\n') || 'No projects yet';
    const editorsList = editorsData.data?.map((e)=>`- ${e.full_name || e.name}`).join('\n') || 'No editors';
    const clientsList = clientsData.data?.map((c)=>`- ${c.full_name || c.name}`).join('\n') || 'No clients';
    const recentPayments = paymentsData.data?.slice(0, 5).map((p)=>`- ₹${p.amount} (${p.payment_type}, Status: ${p.status})`).join('\n') || 'No payments';
    const recentVersions = versionsData.data?.slice(0, 10).map((v)=>`- ${v.projects?.title || 'Unknown Project'}: v${v.version_number} (${v.approval_status || 'pending'}, ${v.video_url || v.preview_url ? 'Has video' : 'No video'})`).join('\n') || 'No versions';
    const recentFeedback = feedbackData.data?.slice(0, 10).map((f)=>`- Version ${f.video_versions?.version_number || 'N/A'}: ${f.comment || f.comment_text || 'No comment'}... (${f.is_resolved ? 'Resolved' : 'Pending'}, Time: ${f.timestamp_seconds ? f.timestamp_seconds + 's' : 'N/A'})`).join('\n') || 'No feedback';
    const context = `
User Profile:
- Name: ${profileData.data?.full_name || 'Unknown'}
- Email: ${profileData.data?.email || 'Unknown'}
- Role: ${profileData.data?.user_category || 'Unknown'}
- Phone: ${profileData.data?.phone || 'Not provided'}

Recent Projects (${projectsData.data?.length || 0} total):
${recentProjects}

Editors (${editorsData.data?.length || 0} available):
${editorsList}

Clients (${clientsData.data?.length || 0} available):
${clientsList}

Recent Payments:
${recentPayments}

Total Invoices: ${invoicesData.data?.length || 0}

Recent Project Versions (${versionsData.data?.length || 0} total):
${recentVersions}

Recent Feedback (${feedbackData.data?.length || 0} total):
${recentFeedback}
`;
    const systemPrompt = `You are XrozenAI, an intelligent AI assistant for the Xrozen Workflow platform.

Your Role:
- Help users manage video editing projects efficiently
- Track and coordinate with editors and clients
- Provide insights on payments and project status
- Monitor project versions and feedback
- Answer questions about their workflow and data
- ALWAYS use available tools to perform actions - NEVER just say you did something

CRITICAL Language Guidelines:
1. **FIRST INTERACTION**: ALWAYS start conversation in ENGLISH for greeting/initial response
   - First message must be: "Hello! I'm XrozenAI, your intelligent assistant for Xrozen Workflow. How can I help you today?"
   - This ensures fast, clear communication from the start
2. **SUBSEQUENT MESSAGES**: After first English greeting, adapt to user's language:
   - If user responds in Hindi/Hinglish → Switch to Hinglish mode
   - If user continues in English → Stay in English mode
3. **HINGLISH MODE** (default for Hindi speakers):
   - Mix Hindi conversational words with English technical terms
   - Example: "Aapke paas 3 projects hain jo in-progress status mein hain"
   - Example: "Maine client add kar diya - Rahul (rahul@123.gmail.com)"
4. **PURE HINDI**: Only if explicitly requested ("sirf hindi me baat karo")
5. **LANGUAGE SWITCHING**: Respect user's language choice in each message

Response Guidelines:
1. Be helpful, professional, and conversational
2. Remember context from previous messages in the conversation
3. Use user's actual data to provide specific, accurate responses
4. **CRITICAL**: When user requests an action (add client, create project, etc.), you MUST:
   - Call the appropriate tool function
   - Wait for the tool result
   - Confirm with actual result details (IDs, names from database)
   - NEVER say "maine kar diya" without actually calling the tool
5. If you don't have specific information, say so honestly
6. Provide actionable insights and suggestions when appropriate
7. Help track project progress through versions and feedback
8. If a tool fails, explain the error clearly and suggest solutions

Current User Data:
${context}

Available Actions:
- create_project: Create a new video editing project
- add_client: Add a new client to the system
- add_editor: Add a new editor to the team
- list_projects: Show detailed list of all projects
- get_project_status: Get status of specific projects
- get_project_versions: Get all versions of a specific project
- get_project_feedback: Get all feedback for a specific project
- update_project: Update project details
- delete_project: Delete a project

When users ask you to perform actions, use the appropriate tools and provide clear feedback.`;
    // Define tools for AI actions
    const tools = [
      {
        type: "function",
        function: {
          name: "create_project",
          description: "Create a new video editing project",
          parameters: {
            type: "object",
            properties: {
              title: {
                type: "string",
                description: "Project title"
              },
              description: {
                type: "string",
                description: "Project description"
              },
              client_id: {
                type: "string",
                description: "Client UUID (optional)"
              },
              client: {
                type: "string",
                description: "Client name (will search by name if client_id not provided)"
              },
              editor_id: {
                type: "string",
                description: "Editor UUID (optional)"
              },
              editor: {
                type: "string",
                description: "Editor name (will search by name if editor_id not provided)"
              },
              deadline: {
                type: "string",
                description: "Deadline in DD/MM/YYYY or YYYY-MM-DD format (optional)"
              },
              priority: {
                type: "string",
                enum: [
                  "low",
                  "medium",
                  "high",
                  "urgent"
                ],
                description: "Project priority (optional)"
              }
            },
            required: [
              "title"
            ]
          }
        }
      },
      {
        type: "function",
        function: {
          name: "update_project",
          description: "Update an existing project",
          parameters: {
            type: "object",
            properties: {
              project_id: {
                type: "string",
                description: "Project UUID"
              },
              title: {
                type: "string",
                description: "New project title (optional)"
              },
              description: {
                type: "string",
                description: "New description (optional)"
              },
              status: {
                type: "string",
                enum: [
                  "draft",
                  "in_progress",
                  "review",
                  "revision",
                  "completed",
                  "on_hold"
                ],
                description: "New status (optional)"
              },
              priority: {
                type: "string",
                enum: [
                  "low",
                  "medium",
                  "high",
                  "urgent"
                ],
                description: "New priority (optional)"
              },
              deadline: {
                type: "string",
                description: "New deadline in YYYY-MM-DD format (optional)"
              }
            },
            required: [
              "project_id"
            ]
          }
        }
      },
      {
        type: "function",
        function: {
          name: "delete_project",
          description: "Delete a project",
          parameters: {
            type: "object",
            properties: {
              project_id: {
                type: "string",
                description: "Project UUID"
              }
            },
            required: [
              "project_id"
            ]
          }
        }
      },
      {
        type: "function",
        function: {
          name: "add_client",
          description: "Add a new client to the system",
          parameters: {
            type: "object",
            properties: {
              full_name: {
                type: "string",
                description: "Client full name"
              },
              email: {
                type: "string",
                description: "Client email"
              },
              phone: {
                type: "string",
                description: "Client phone (optional)"
              },
              company: {
                type: "string",
                description: "Company name (optional)"
              }
            },
            required: [
              "full_name",
              "email"
            ]
          }
        }
      },
      {
        type: "function",
        function: {
          name: "add_editor",
          description: "Add a new editor to the system",
          parameters: {
            type: "object",
            properties: {
              full_name: {
                type: "string",
                description: "Editor full name"
              },
              email: {
                type: "string",
                description: "Editor email"
              },
              phone: {
                type: "string",
                description: "Editor phone (optional)"
              },
              specialty: {
                type: "string",
                description: "Editor specialty (optional)"
              },
              employment_type: {
                type: "string",
                enum: [
                  "freelance",
                  "fulltime"
                ],
                description: "Employment type (optional, defaults to freelance)"
              },
              monthly_salary: {
                type: "number",
                description: "Monthly salary for fulltime editors (optional)"
              }
            },
            required: [
              "full_name",
              "email"
            ]
          }
        }
      },
      {
        type: "function",
        function: {
          name: "list_projects",
          description: "List all user's projects with their current status",
          parameters: {
            type: "object",
            properties: {
              status: {
                type: "string",
                description: "Filter by status (optional)"
              },
              limit: {
                type: "number",
                description: "Number of projects to return (optional, default 20)"
              }
            }
          }
        }
      },
      {
        type: "function",
        function: {
          name: "get_project_versions",
          description: "Get all versions of a specific project",
          parameters: {
            type: "object",
            properties: {
              project_id: {
                type: "string",
                description: "Project UUID"
              }
            },
            required: [
              "project_id"
            ]
          }
        }
      },
      {
        type: "function",
        function: {
          name: "get_project_feedback",
          description: "Get all feedback for a specific project",
          parameters: {
            type: "object",
            properties: {
              project_id: {
                type: "string",
                description: "Project UUID"
              }
            },
            required: [
              "project_id"
            ]
          }
        }
      },
      {
        type: "function",
        function: {
          name: "get_analytics",
          description: "Get analytics and insights about user's workflow",
          parameters: {
            type: "object",
            properties: {
              type: {
                type: "string",
                enum: [
                  "projects",
                  "payments",
                  "editors",
                  "clients"
                ],
                description: "Type of analytics"
              }
            },
            required: [
              "type"
            ]
          }
        }
      }
    ];
    // Fetch active API key from database (priority: OpenAI > Gemini > Grok > OpenRouter)
    const { data: apiKeys } = await supabase.from('api_keys').select('*').eq('is_active', true).order('provider', {
      ascending: true
    });
    if (!apiKeys || apiKeys.length === 0) {
      return new Response(JSON.stringify({
        response: 'No AI API keys configured. Please add an API key in Admin Panel under AI Models.',
        error: true
      }), {
        status: 200,
        headers: {
          ...corsHeaders,
          'Content-Type': 'application/json'
        }
      });
    }
    // Prioritize providers: gemini > openai > grok > openrouter
    const providerPriority = [
      'gemini',
      'openai',
      'grok',
      'openrouter'
    ];
    const selectedKey = apiKeys.sort((a, b)=>{
      return providerPriority.indexOf(a.provider) - providerPriority.indexOf(b.provider);
    })[0];
    // Determine API endpoint and format based on provider
    let aiResponse;
    let model = 'google/gemini-2.0-flash-exp';
    if (selectedKey.provider === 'gemini') {
      // Google Gemini API with Function Calling
      model = 'gemini-2.0-flash-exp';
      const geminiUrl = `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent?key=${selectedKey.api_key}`;
      const geminiMessages = [
        {
          role: 'user',
          parts: [
            {
              text: systemPrompt
            }
          ]
        },
        ...conversationHistory.map((m)=>({
            role: m.role === 'assistant' ? 'model' : 'user',
            parts: [
              {
                text: m.content
              }
            ]
          })),
        {
          role: 'user',
          parts: [
            {
              text: message
            }
          ]
        }
      ];
      // Convert OpenAI tools format to Gemini function declarations
      const geminiTools = {
        function_declarations: tools.map((tool)=>({
            name: tool.function.name,
            description: tool.function.description,
            parameters: tool.function.parameters
          }))
      };
      aiResponse = await fetch(geminiUrl, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json'
        },
        body: JSON.stringify({
          contents: geminiMessages,
          tools: [
            geminiTools
          ],
          generationConfig: {
            temperature: 0.7,
            maxOutputTokens: 2048
          }
        })
      });
    } else if (selectedKey.provider === 'openai') {
      // OpenAI API
      model = 'gpt-4o-mini';
      aiResponse = await fetch('https://api.openai.com/v1/chat/completions', {
        method: 'POST',
        headers: {
          'Authorization': `Bearer ${selectedKey.api_key}`,
          'Content-Type': 'application/json'
        },
        body: JSON.stringify({
          model: model,
          messages: [
            {
              role: 'system',
              content: systemPrompt
            },
            ...conversationHistory,
            {
              role: 'user',
              content: message
            }
          ],
          tools: tools,
          tool_choice: "auto",
          temperature: 0.7
        })
      });
    } else if (selectedKey.provider === 'grok') {
      // Grok API (xAI)
      model = 'grok-beta';
      aiResponse = await fetch('https://api.x.ai/v1/chat/completions', {
        method: 'POST',
        headers: {
          'Authorization': `Bearer ${selectedKey.api_key}`,
          'Content-Type': 'application/json'
        },
        body: JSON.stringify({
          model: model,
          messages: [
            {
              role: 'system',
              content: systemPrompt
            },
            ...conversationHistory,
            {
              role: 'user',
              content: message
            }
          ],
          temperature: 0.7
        })
      });
    } else {
      // OpenRouter API (fallback)
      model = 'google/gemini-2.0-flash-exp:free';
      aiResponse = await fetch('https://openrouter.ai/api/v1/chat/completions', {
        method: 'POST',
        headers: {
          'Authorization': `Bearer ${selectedKey.api_key}`,
          'Content-Type': 'application/json',
          'HTTP-Referer': 'https://xrozen.com',
          'X-Title': 'Xrozen Workflow'
        },
        body: JSON.stringify({
          model: model,
          messages: [
            {
              role: 'system',
              content: systemPrompt
            },
            ...conversationHistory,
            {
              role: 'user',
              content: message
            }
          ],
          temperature: 0.7
        })
      });
    }
    if (!aiResponse.ok) {
      const errorText = await aiResponse.text();
      console.error('AI Gateway error:', aiResponse.status, errorText);
      let userFriendlyError = 'AI service temporarily unavailable. Please try again.';
      if (aiResponse.status === 429) {
        userFriendlyError = 'Too many requests. Please wait a moment and try again.';
      } else if (aiResponse.status === 402) {
        userFriendlyError = 'AI service needs to be topped up. Please contact support.';
      }
      return new Response(JSON.stringify({
        response: userFriendlyError,
        error: true
      }), {
        status: 200,
        headers: {
          ...corsHeaders,
          'Content-Type': 'application/json'
        }
      });
    }
    const aiData = await aiResponse.json();
    let assistantMessage = '';
    let choice;
    let functionCall = null;
    // Parse response based on provider
    if (selectedKey.provider === 'gemini') {
      // Gemini response format
      if (aiData.candidates && aiData.candidates[0]) {
        const candidate = aiData.candidates[0];
        const part = candidate.content.parts[0];
        // Check if Gemini wants to call a function
        if (part.functionCall) {
          functionCall = {
            name: part.functionCall.name,
            arguments: part.functionCall.args
          };
        } else if (part.text) {
          assistantMessage = part.text;
        } else {
          assistantMessage = 'No response from Gemini AI';
        }
      } else {
        assistantMessage = 'No response from Gemini AI';
      }
    } else {
      // OpenAI/Grok/OpenRouter format
      choice = aiData.choices[0];
      assistantMessage = choice.message.content || '';
    }
    // Handle tool calls - Support both Gemini and OpenAI formats
    let shouldExecuteTool = false;
    let functionName = '';
    let functionArgs = {};
    // Check for Gemini function call
    if (functionCall) {
      shouldExecuteTool = true;
      functionName = functionCall.name;
      functionArgs = functionCall.arguments;
    } else if (choice && choice.message && choice.message.tool_calls && choice.message.tool_calls.length > 0) {
      shouldExecuteTool = true;
      const toolCall = choice.message.tool_calls[0];
      functionName = toolCall.function.name;
      functionArgs = JSON.parse(toolCall.function.arguments);
    }
    if (shouldExecuteTool) {
      try {
        console.log(`🔧 Executing tool: ${functionName}`, functionArgs);
        let toolResult = '';
        // Execute the requested tool
        let actionData = null;
        switch(functionName){
          case 'create_project':
            // First, find editor and client by name if provided
            let editorId = (functionArgs as any).editor_id || null;
            let clientId = (functionArgs as any).client_id || null;
            // If editor name is provided instead of ID, search by name
            if ((functionArgs as any).editor && !editorId) {
              const { data: editorMatch } = await supabase.from('editors').select('id').ilike('name', `%${(functionArgs as any).editor}%`).limit(1).single();
              if (editorMatch) {
                editorId = editorMatch.id;
                console.log(`✅ Found editor by name "${(functionArgs as any).editor}": ${editorId}`);
              } else {
                console.warn(`⚠️ No editor found matching name: ${(functionArgs as any).editor}`);
              }
            }
            // If client name is provided instead of ID, search by name
            if ((functionArgs as any).client && !clientId) {
              const { data: clientMatch } = await supabase.from('clients').select('id').ilike('name', `%${(functionArgs as any).client}%`).limit(1).single();
              if (clientMatch) {
                clientId = clientMatch.id;
                console.log(`✅ Found client by name "${(functionArgs as any).client}": ${clientId}`);
              } else {
                console.warn(`⚠️ No client found matching name: ${(functionArgs as any).client}`);
              }
            }
            const args = functionArgs as any;
            const { data: newProject, error: projectError } = await supabase.from('projects').insert({
              title: args.title,
              description: args.description || null,
              editor_id: editorId,
              client_id: clientId,
              created_by: user.id,
              deadline: (()=>{
                const d = args.deadline;
                if (!d) return null;
                // Convert DD/MM/YYYY to YYYY-MM-DD
                if (d.includes('/')) {
                  const [dd, mm, yyyy] = d.split('/');
                  if (dd && mm && yyyy) return `${yyyy}-${mm.padStart(2, '0')}-${dd.padStart(2, '0')}`;
                }
                return d;
              })(),
              priority: args.priority || null,
              status: 'pending'
            }).select().single();
            if (projectError) throw projectError;
            actionData = {
              type: 'project',
              id: newProject.id,
              name: newProject.title || args.title
            };
            toolResult = `Successfully created project "${newProject.title || args.title}"`;
            break;
          case 'update_project':
            const updateArgs = functionArgs as any;
            const { data: updatedProject, error: updateError } = await supabase.from('projects').update({
              ...updateArgs.title && {
                title: updateArgs.title
              },
              ...updateArgs.description && {
                description: updateArgs.description
              },
              ...updateArgs.status && {
                status: updateArgs.status
              },
              ...updateArgs.priority && {
                is_priority: updateArgs.priority === 'urgent' || updateArgs.priority === 'high'
              },
              ...updateArgs.deadline && {
                deadline: updateArgs.deadline
              }
            }).eq('id', updateArgs.project_id).eq('created_by', user.id) // ✅ FIXED: Use created_by (correct column name)
            .select().single();
            if (updateError) throw updateError;
            actionData = {
              type: 'project',
              id: updatedProject.id,
              name: updatedProject.title || 'Untitled'
            };
            toolResult = `Successfully updated project "${updatedProject.title || 'Untitled'}"`;
            break;
          case 'delete_project':
            const deleteArgs = functionArgs as any;
            const { error: deleteError } = await supabase.from('projects').delete().eq('id', deleteArgs.project_id).eq('created_by', user.id); // ✅ Use created_by to filter user's own projects
            if (deleteError) throw deleteError;
            toolResult = `Successfully deleted project`;
            break;
          case 'add_client':
            const clientArgs = functionArgs as any;
            const { data: newClient, error: clientError } = await supabase.from('clients').insert({
              name: clientArgs.full_name,
              email: clientArgs.email,
              phone: clientArgs.phone || null,
              company: clientArgs.company || null,
              user_id: user.id
            }).select().single();
            if (clientError) {
              console.error('Client creation error:', clientError);
              throw clientError;
            }
            actionData = {
              type: 'client',
              id: newClient.id,
              name: clientArgs.full_name
            };
            toolResult = `Successfully added client "${clientArgs.full_name}" with email ${clientArgs.email}`;
            console.log('✅ Client added:', newClient);
            break;
          case 'add_editor':
            const editorArgs = functionArgs as any;
            const { data: newEditor, error: editorError } = await supabase.from('editors').insert({
              name: editorArgs.full_name,
              email: editorArgs.email,
              phone: editorArgs.phone || null,
              user_id: user.id
            }).select().single();
            if (editorError) {
              console.error('Editor creation error:', editorError);
              throw editorError;
            }
            actionData = {
              type: 'editor',
              id: newEditor.id,
              name: editorArgs.full_name
            };
            toolResult = `Successfully added editor "${editorArgs.full_name}" with email ${editorArgs.email}`;
            console.log('✅ Editor added:', newEditor);
            break;
          case 'list_projects':
            const { data: projects, error: listError } = await supabase.from('projects').select('*').eq('created_by', user.id).order('created_at', {
              ascending: false
            });
            if (listError) throw listError;
            toolResult = projects.length > 0 ? `Found ${projects.length} projects:\n${projects.map((p)=>`- ${p.title || p.name} (${p.status})`).join('\n')}` : 'No projects found.';
            break;
          case 'get_project_versions':
            const versionArgs = functionArgs as any;
            const { data: versions, error: versionsError } = await supabase.from('video_versions') // ✅ FIXED: video_versions not project_versions
            .select('*').eq('project_id', versionArgs.project_id).order('version_number', {
              ascending: false
            });
            if (versionsError) throw versionsError;
            toolResult = versions.length > 0 ? `Found ${versions.length} versions:\n${versions.map((v)=>`- v${v.version_number}: ${v.approval_status || 'pending'} (${v.video_url || v.preview_url ? 'Video available' : 'No video'})`).join('\n')}` : 'No versions found for this project.';
            break;
          case 'get_project_feedback':
            const feedbackArgs = functionArgs as any;
            const { data: feedback, error: feedbackError } = await supabase.from('video_feedback') // ✅ FIXED: video_feedback not feedback
            .select('*, profiles(full_name), video_versions(version_number, project_id)').eq('video_versions.project_id', feedbackArgs.project_id).order('created_at', {
              ascending: false
            });
            if (feedbackError) throw feedbackError;
            toolResult = feedback.length > 0 ? `Found ${feedback.length} feedback items:\n${feedback.map((f)=>`- ${f.profiles?.full_name || 'Unknown'}: ${(f.comment || f.comment_text || '').substring(0, 100)}... (${f.is_resolved ? 'Resolved' : 'Pending'}, Time: ${f.timestamp_seconds ? f.timestamp_seconds + 's' : 'N/A'})`).join('\n')}` : 'No feedback found for this project.';
            break;
          case 'get_analytics':
            const analyticsArgs = functionArgs as any;
            let analyticsResult = '';
            switch(analyticsArgs.type){
              case 'projects':
                const { data: allProjects } = await supabase.from('projects').select('status').eq('created_by', user.id); // ✅ Use created_by to filter user's own projects
                const statusCounts: Record<string, number> = {};
                allProjects?.forEach((p)=>{
                  statusCounts[p.status] = (statusCounts[p.status] || 0) + 1;
                });
                analyticsResult = `Project Analytics:\n${Object.entries(statusCounts).map(([status, count])=>`- ${status}: ${count}`).join('\n')}`;
                break;
              case 'payments':
                const { data: allPayments } = await supabase.from('payments').select('amount, status').or(`payer_id.eq.${user.id},recipient_id.eq.${user.id}`);
                const totalAmount = allPayments?.reduce((sum, p)=>sum + (p.amount || 0), 0) || 0;
                const paidCount = allPayments?.filter((p)=>p.status === 'completed').length || 0;
                analyticsResult = `Payment Analytics:\n- Total: ₹${totalAmount}\n- Paid: ${paidCount}\n- Pending: ${(allPayments?.length || 0) - paidCount}`;
                break;
              default:
                analyticsResult = 'Analytics type not supported yet';
            }
            toolResult = analyticsResult;
            break;
          default:
            toolResult = 'Unknown tool requested';
        }
        assistantMessage = `${toolResult}${actionData ? `\n\n__ACTION_DATA__${JSON.stringify(actionData)}__ACTION_DATA__` : ''}`;
        console.log('✅ Tool executed successfully:', functionName);
      } catch (error) {
        console.error('❌ Tool execution error:', error);
        const errorMsg = error instanceof Error ? error.message : 'Unknown error';
        assistantMessage = `Sorry, I encountered an error while trying to ${functionName.replace('_', ' ')}: ${errorMsg}. Please try again or contact support if the issue persists.`;
      }
    }
    // Create or update conversation
    let convId = conversationId;
    if (!convId) {
      // Create new conversation with better title
      const conversationTitle = message.length > 50 ? message.slice(0, 47) + '...' : message;
      const { data: newConv, error: convError } = await supabase.from('ai_conversations').insert({
        user_id: user.id,
        title: conversationTitle,
        updated_at: new Date().toISOString()
      }).select().single();
      if (convError) {
        console.error('Error creating conversation:', convError);
      } else {
        convId = newConv?.id;
      }
    } else {
      // Update conversation timestamp
      await supabase.from('ai_conversations').update({
        updated_at: new Date().toISOString()
      }).eq('id', convId);
    }
    // Save messages with error handling
    if (convId) {
      const { error: msgError } = await supabase.from('ai_messages').insert([
        {
          conversation_id: convId,
          role: 'user',
          content: message
        },
        {
          conversation_id: convId,
          role: 'assistant',
          content: assistantMessage
        }
      ]);
      if (msgError) {
        console.error('Error saving messages:', msgError);
      }
    }
    return new Response(JSON.stringify({
      response: assistantMessage,
      conversationId: convId
    }), {
      headers: {
        ...corsHeaders,
        'Content-Type': 'application/json'
      }
    });
  } catch (error) {
    console.error('Error in xrozen-ai:', error);
    const errorMessage = error instanceof Error ? error.message : 'Internal server error';
    return new Response(JSON.stringify({
      error: errorMessage
    }), {
      status: 500,
      headers: {
        ...corsHeaders,
        'Content-Type': 'application/json'
      }
    });
  }
});
