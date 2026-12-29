import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.49.1';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
};

function json(body: Record<string, unknown>, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders });
  }
  if (request.method !== 'POST') {
    return json({ error: 'Method not allowed' }, 405);
  }

  try {
    const authorization = request.headers.get('Authorization');
    if (!authorization) {
      return json({ error: 'Missing authorization' }, 401);
    }

    const supabaseUrl = Deno.env.get('SUPABASE_URL');
    const anonKey = Deno.env.get('SUPABASE_ANON_KEY');
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
    if (!supabaseUrl || !anonKey || !serviceRoleKey) {
      return json({ error: 'Server configuration is incomplete' }, 500);
    }

    const userClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const {
      data: { user },
      error: userError,
    } = await userClient.auth.getUser();
    if (userError || !user) {
      return json({ error: 'Invalid or expired session' }, 401);
    }

    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });

    const paths = new Set<string>();
    const avatarPath = user.user_metadata?.avatar_path;
    if (typeof avatarPath === 'string' && avatarPath.length > 0) {
      paths.add(avatarPath);
    }

    const { data: trades, error: tradesError } = await admin
      .from('trades')
      .select('entry_image,exit_image')
      .eq('user_id', user.id);
    if (tradesError && tradesError.code !== '42703') {
      throw new Error(`Could not read account media: ${tradesError.message}`);
    }
    if (!tradesError) {
      for (const trade of trades ?? []) {
        for (const value of [trade.entry_image, trade.exit_image]) {
          if (typeof value === 'string' && value.length > 0) paths.add(value);
        }
      }
    }

    if (paths.size > 0) {
      const { error: storageError } = await admin.storage
        .from('journal-media')
        .remove([...paths]);
      if (storageError) {
        throw new Error(`Could not delete account media: ${storageError.message}`);
      }
    }

    const { error: deleteError } = await admin.auth.admin.deleteUser(user.id);
    if (deleteError) {
      throw new Error(`Could not delete account: ${deleteError.message}`);
    }

    return json({ deleted: true });
  } catch (error) {
    const message = error instanceof Error ? error.message : 'Deletion failed';
    return json({ error: message }, 500);
  }
});
