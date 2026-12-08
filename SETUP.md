# LockIn Gaming — setup checklist

## 1. Publish the static site

1. Upload the contents of this folder to the root of the GitHub repository (not the ZIP file itself).
2. Ensure `index.html` is in the repository root and the `assets` folder is beside it.
3. Connect the GitHub repository to Cloudflare Pages (or another static host).
4. For a plain HTML site, use no build command and set the output directory to `/` or the repository root as directed by the host.
5. Test the published URL on a phone and desktop.

## 2. Create the Supabase project

1. Create a free Supabase project.
2. Open SQL Editor and run `supabase/schema.sql`.
3. Configure Authentication (email confirmation, password policy, redirect URLs, and abuse protection).
4. Add the Supabase project URL and publishable/anon key to a future client integration. Never put the `service_role` key in browser code.
5. Test account creation, profile creation, follow/unfollow, squad posts, community posts, and private message access using separate test accounts.

## 3. Admin controls

Admin roles must be assigned only through a trusted server/admin process. Never allow a browser user to set their own `user_roles.role` value. Add moderation audit logging and test admin-only actions before launch.

## 4. Premium subscriptions — $4.99/month planned

1. Create a Stripe account only when ready to accept payments.
2. Create the $4.99/month recurring product/price.
3. Implement a trusted server endpoint and Stripe webhook to verify signed events and update `public.subscriptions`.
4. Grant premium access only when the server-verified subscription status is `active` (and optionally `trialing` if that policy is chosen) and the paid-through period is current.
5. Handle cancellation, failed payments, refunds, disputes, and webhook retries.
6. Never trust a client-side flag or browser-supplied subscription status.
7. Test with Stripe test mode before enabling live payments.

## 5. Before public launch

- Confirm all brand copy and social links.
- Add the real LootVault store URL when ready.
- Decide privacy policy, terms, community rules, age policy, and moderation/reporting process.
- Configure email sender and account recovery.
- Add spam/rate limiting and content moderation.
- Test responsive layouts, keyboard navigation, screen readers, and browser compatibility.
- Verify every feature end-to-end; remove all preview labels only after real functionality is live.
