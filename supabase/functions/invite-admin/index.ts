import { createClient } from 'npm:@supabase/supabase-js@2'

const allowedOrigins = new Set([
  'https://darkphanton0.github.io',
  'http://127.0.0.1:8094',
  'http://localhost:8094',
])

function defaultKey(environmentValue: string | undefined) {
  if (!environmentValue) return null
  try {
    const keys: unknown = JSON.parse(environmentValue)
    if (typeof keys === 'object' && keys !== null && 'default' in keys) {
      const key = keys.default
      return typeof key === 'string' ? key : null
    }
  } catch (error) {
    console.error('Could not read the injected Supabase key configuration:', error)
  }
  return null
}

function response(body: Record<string, unknown>, status: number, origin: string | null) {
  const headers = new Headers({
    'Content-Type': 'application/json',
    'Vary': 'Origin',
  })
  if (origin && allowedOrigins.has(origin)) {
    headers.set('Access-Control-Allow-Origin', origin)
    headers.set('Access-Control-Allow-Headers', 'authorization, apikey, content-type')
    headers.set('Access-Control-Allow-Methods', 'POST, OPTIONS')
  }
  return new Response(JSON.stringify(body), { status, headers })
}

Deno.serve(async (request: Request) => {
  const origin = request.headers.get('origin')
  if (origin && !allowedOrigins.has(origin)) {
    return response({ error: 'Origin not allowed' }, 403, null)
  }
  if (request.method === 'OPTIONS') return response({}, 200, origin)
  if (request.method !== 'POST') return response({ error: 'Method not allowed' }, 405, origin)

  const authorization = request.headers.get('authorization')
  if (!authorization) return response({ error: 'Authentication required' }, 401, origin)

  const supabaseUrl = Deno.env.get('SUPABASE_URL')
  const publishableKey = defaultKey(Deno.env.get('SUPABASE_PUBLISHABLE_KEYS'))
  const secretKey = defaultKey(Deno.env.get('SUPABASE_SECRET_KEYS'))
  if (!supabaseUrl || !publishableKey || !secretKey) {
    console.error('Required Supabase function environment variables are missing.')
    return response({ error: 'Admin invitation is not configured' }, 500, origin)
  }

  const callerClient = createClient(supabaseUrl, publishableKey, {
    global: { headers: { Authorization: authorization } },
    auth: { autoRefreshToken: false, persistSession: false },
  })
  const { data: userData, error: userError } = await callerClient.auth.getUser()
  if (userError || !userData.user) return response({ error: 'Authentication required' }, 401, origin)

  const { data: isAdmin, error: permissionError } = await callerClient.rpc('agendamento_is_admin')
  if (permissionError) {
    console.error('Could not verify administrator permission:', permissionError.message)
    return response({ error: 'Could not verify administrator access' }, 500, origin)
  }
  if (isAdmin !== true) return response({ error: 'Administrative access required' }, 403, origin)

  let payload: { email?: unknown }
  try {
    payload = await request.json()
  } catch {
    return response({ error: 'Invalid request body' }, 400, origin)
  }

  const email = typeof payload.email === 'string' ? payload.email.trim().toLowerCase() : ''
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || email.length > 254) {
    return response({ error: 'Enter a valid email address' }, 400, origin)
  }

  const adminClient = createClient(supabaseUrl, secretKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  })
  const { data: invitation, error: inviteError } = await adminClient.auth.admin.inviteUserByEmail(email)
  if (inviteError) {
    const alreadyRegistered = /already|registered|exists/i.test(inviteError.message)
    return response({
      error: alreadyRegistered
        ? 'This email already has an account. Add it from the registered-account form.'
        : 'Could not send the invitation. Check the email settings and try again.',
    }, alreadyRegistered ? 409 : 400, origin)
  }

  const invitedUserId = invitation.user?.id
  if (!invitedUserId) {
    console.error('Invitation did not return a user ID.')
    return response({ error: 'Invitation was sent but admin access could not be assigned' }, 500, origin)
  }

  const { error: grantError } = await adminClient
    .from('agendamento_admins')
    .upsert({ user_id: invitedUserId }, { onConflict: 'user_id', ignoreDuplicates: true })
  if (grantError) {
    console.error('Could not grant administrator access after invitation:', grantError.message)
    return response({ error: 'Invitation was sent but admin access could not be assigned' }, 500, origin)
  }

  return response({ email, invited: true }, 200, origin)
})
