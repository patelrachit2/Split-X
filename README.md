# SplitX

SplitX is a Flutter split-expense app backed by Google Apps Script and a Google Sheet. The original screens and green/mint theme are retained. Accounts, groups, members, expenses, splits, settlements, activity, notification inbox, and notification preferences are stored remotely. Group balances and analytics are calculated by the Apps Script backend from the saved rows.

## Deploy the Sheets backend

1. Create a Google Sheet for SplitX.
2. Open **Extensions → Apps Script**, replace the editor contents with `apps_script/Code.gs`, and save.
3. In Apps Script, choose **Deploy → New deployment → Web app**. Set **Execute as** to your account and access to **Anyone**, then deploy and approve the requested Sheets and email permissions. The app itself authenticates users with its account/session API; do not share the sheet with app users.
4. Copy the deployment URL ending in `/exec`. The first API request creates the required tabs and column headers.
5. Import `postman/SplitX.postman_collection.json` into Postman, set `apiUrl`, `email`, and `password`, then run **Health**, **Request sign-up email code**, and **Sign up** (enter the emailed code in the `otp` variable). The collection saves the returned token for later requests.

The Apps Script account must be allowed to send mail for sign-up verification, password reset, and member invitations. Those mail actions consume Apps Script mail quota. Pending group invitations become active after the invited email registers.

## Configure Flutter

Install dependencies and generate the Retrofit client:

```sh
flutter pub get
dart run build_runner build --delete-conflicting-outputs
```

Run on Android/iOS with the Apps Script deployment URL:

```sh
flutter run --dart-define=SPLITX_API_URL=https://script.google.com/macros/s/DEPLOYMENT_ID/exec
```

The web build needs a CORS-enabled proxy because browsers block direct Retrofit requests to Apps Script. `proxy/worker.js` is a Cloudflare Worker proxy: deploy it, set its `SCRIPT_URL` variable to the Apps Script `/exec` URL, then build web with the Worker URL:

```sh
flutter build web --dart-define=SPLITX_API_URL=https://YOUR-WORKER.workers.dev/
```

Use the same proxy URL in Postman if you want to exercise the browser-facing path. Keep the Google Sheet private; the Worker forwards API calls but does not expose sheet contents directly.

## API operations

Supported actions include `signup.request`, `signup`, `login`, `logout`, `forgotPassword`, `verifyOtp`, `resetPassword`, `profile.get`, `profile.update`, `groups.list/create/get/join/update/leave/delete`, `members.list/invite`, `expenses.list/create/update/delete`, `settlements.list/create`, `notes.list/create`, `activity.list`, `analytics.get`, `notifications.list/read`, `preferences.get/set`, and `rating.get/submit`. Authenticated requests include the session `token` in the JSON body.

Group net balances are payer totals minus each member's recorded split, adjusted by settlements. Expense splits must total the expense amount. Analytics totals, category/group distributions, trend buckets, and current lent/borrowed balances are computed in Apps Script from the sheet data.

## Setup boundaries

Deployment, Google account authorization, and a real UPI payment confirmation require your account/device. UPI handoff only opens a payment app; SplitX asks you to confirm the transfer before it writes a settlement. Configure each recipient's UPI ID in their profile before relying on the UPI handoff.
