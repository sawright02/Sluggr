// Deletes the signed-in user's account for good.
//
// POST -> { "deleted": true }
//
// The account deleted is always the caller's own: nothing in the request says
// whose. The database deletes their collections, and the cards in them, along
// with it.

import { withSupabase } from 'npm:@supabase/server@1';

function error(status: number, message: string): Response {
  return Response.json({ error: message }, { status });
}

export default {
  fetch: withSupabase({ auth: 'user' }, async (request, ctx) => {
    if (request.method !== 'POST') return error(405, 'Use POST.');

    const userId = ctx.userClaims?.id;
    if (!userId) return error(401, 'Sign in first.');

    const { error: authError } = await ctx.supabaseAdmin.auth.admin.deleteUser(
      userId,
    );
    if (authError) {
      console.error('Could not delete an account:', authError.message);
      return error(500, 'Could not delete the account.');
    }
    return Response.json({ deleted: true });
  }),
};
