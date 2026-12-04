# Releasing Fizzarium on Google Play

Rules checked 4 Dec 2026:
- New **personal** developer accounts must run a **closed test with at least 12 testers,
  opted in for 14 days in a row**, before "Apply for production" unlocks. Google then
  reviews that application, usually within 7 days.
  ([Google help](https://support.google.com/googleplay/android-developer/answer/14151465))
- New apps must **target Android 16 (API 36)**. Godot 4.7.2's Gradle build already does.
  ([Android docs](https://developer.android.com/google/play/requirements/target-sdk))
- Play only accepts **.aab** (App Bundle) uploads, signed with an **upload key**.

So: the earliest public launch is ~3 weeks after the closed test starts. Start it ASAP,
with whatever build exists. Testers get every update automatically.

## One-time setup (Bart)
1. Create the Play Console account as **IzzyProductions** (personal, $25, ID check).
2. Add 3 repo secrets (GitHub > Settings > Secrets and variables > Actions), values in the
   project files `fizzarium/play-upload-key/`:
   `ANDROID_UPLOAD_KEYSTORE_B64`, `ANDROID_UPLOAD_KEYSTORE_PASSWORD`, `ANDROID_UPLOAD_KEY_ALIAS`.
   Keep a backup of that folder somewhere private (password manager / USB).
3. Enable GitHub Pages: Settings > Pages > Deploy from branch `main`, folder `/docs`.
   Privacy policy is then at https://bcavz.github.io/Fizzarium/privacy-policy/
4. Replace `CONTACT_EMAIL` in `docs/privacy-policy.md` and `store/listing/en-US.md`.

## First upload (starts the 14-day clock)
1. Play Console > Create app: name Fizzarium, Game, Free.
2. Fill **App content** using `store/listing/policy-answers.md`.
3. Fill **Main store listing** using `store/listing/en-US.md` and the images in `store/`.
4. GitHub > Actions > "Android release (Play)" > Run workflow. Download the `.aab` artifact.
5. Play Console > Testing > Closed testing > Create track > upload the `.aab`.
   Accept **Play App Signing** (Google keeps the real key; ours only signs uploads).
6. Testers: make a Google Group (or email list) with **15+ people** (margin for drop-outs).
   Share the opt-in link. They must stay opted in 14 days and actually play.
7. Send for review. Clock starts when ~12 testers are opted in.

## Each update
Run the workflow again (version code goes up by itself), upload the new `.aab` to the
closed track. Ask testers for feedback: Google asks about it when you apply for production.

## After 14 days
Dashboard > Apply for production. Answers to prepare: how you found testers, what feedback
you got and what you changed, who the game is for, expected installs in year one.
