# Google Places setup

Food Delivery > **Nearby** and Hotels > **Nearby** show real places from
Google. They are for discovery only: there are no menus or rooms to book, so
nothing can be ordered or reserved from them. Prices are not shown, because
Places does not provide them.

```
app -> places-search Edge Function -> Places API (New)
```

1. In Google Cloud, turn on billing and enable **Places API (New)**.
2. Create a new API key just for the server. Restrict it to Places API (New).
   Do not reuse the Maps key that ships inside the app.
3. Set a daily request quota on the API, and a budget alert.
4. Store the key and deploy the function:

   ```bash
   supabase secrets set GOOGLE_PLACES_API_KEY=...
   supabase functions deploy places-search
   ```

Only signed-in users can call the function. Each search returns at most 10
places and makes one further request per photo, so one search can bill as
many as 11 requests. There is no per-user rate limit yet.

Results are never stored. Keep it that way, and keep the Google Maps credit on
screen: both are conditions of Google's terms.

## Bike taxi fares

The bike taxi screen gets road distance and trip time from the `route-estimate`
function. It uses the same key, so also enable **Routes API** and add it to the
key's restrictions, then deploy:

```bash
supabase functions deploy route-estimate
```

Each "See fare" is one billed request. It uses two-wheeler routing, which
Google bills at a higher rate and marks as beta.

Test both functions with `deno test supabase/functions/`.
