# Kameti ko Firebase se jodna (bilkul free)

Yeh sab Firebase ke **free (Spark) plan** par chalta hai. Koi card nahi, koi Blaze plan nahi.

| Kya | Kaise |
| --- | --- |
| Login | Google account se (SMS OTP free nahi hota, is liye nahi) |
| Data (committee, sheet, chat, activity) | Cloud Firestore |
| Kaun online hai, kaun draw dekh raha hai | Realtime Database |
| Draw | Admin ke phone par secure random se; rules sirf admin ko ijazat dete hain |
| Invite link | `https://<project-id>.web.app/join/...` (Firebase Hosting), ek dafa chalta hai |
| Account delete | App ke andar Profile > Delete account, aur web page `/delete-account` |
| Push notifications | Free plan mein nahi (server chahiye). Baad mein free Cloudflare server se lag sakti hain |

Free plan ki hadd (rozana): Firestore 50,000 reads aur 20,000 writes, Realtime Database par ek waqt mein 100 log online. Shuru mein kaafi hai.

---

## 1. Firebase project banana (phone ya computer, browser mein)

1. https://console.firebase.google.com kholen, **Add project** (ya "Create a project") dabayen.
2. Naam: `kameti`. Google Analytics **off** kar den. **Create project**.

## 2. Google login on karna

1. Left menu: **Build > Authentication > Get started**.
2. **Sign-in method** tab mein **Google** chunen, **Enable** karen.
3. "Project support email" mein apni email chunen, **Save**.

## 3. Android app jodna

1. Project ke home par **Android** ka icon (ya ⚙️ > Project settings > **Add app** > Android).
2. **Android package name**: bilkul yeh likhen: `com.kameti.kameti`
3. **Debug signing certificate SHA-1** mein yeh daalen:
   `7F:55:2E:EE:73:B6:E8:0F:FA:0B:B2:83:EF:55:2D:F3:79:91:73:9B`
4. **Register app**. Agla screen **google-services.json** download karne ka hai, abhi download na karen, **Next, Next, Continue to console**.
5. ⚙️ **Project settings** > neeche **Your apps** mein Kameti Android app > **Add fingerprint** > yeh SHA-256 bhi daalen:
   `43:D2:77:1B:C5:D6:62:2F:B8:7A:E3:14:8B:CB:9A:4C:B5:1E:88:4F:FB:EA:73:46:EA:78:91:1F:3F:37:0E:0E`

## 4. Database banana

1. **Build > Firestore Database > Create database**. Location: `asia-south1 (Mumbai)`. **Start in production mode**. **Create**.
2. **Build > Realtime Database > Create database**. Location jo bhi mile (Singapore ho to woh). **Start in locked mode**. **Enable**.

## 4b. google-services.json download karna

Yeh file **sab kuch on karne ke baad** download karen (Google login aur Realtime Database ki maloomat isi mein aati hai):
⚙️ **Project settings** > **Your apps** > Kameti > **google-services.json** download, aur Claude ko bhej den. Yeh file secret nahi, app ke andar hi jaati hai.

## 5. Security rules lagana (zaroori)

Rules ke baghair koi kuch nahi likh sakta (production mode sab band rakhta hai).

**Aasaan tareeqa (copy paste):**
1. **Firestore Database > Rules** tab. Wahan ka sara text mita kar repo ki file [`firestore.rules`](../firestore.rules) ka sara text paste karen. **Publish**.
2. **Realtime Database > Rules** tab. Sara text mita kar [`database.rules.json`](../database.rules.json) paste karen. **Publish**.

**Ya GitHub se (rules + web pages dono, behtar):** neeche step 7 dekhen.

## 6. App banana

google-services.json milne par Claude app ka naya APK banata hai. Ab app login par Google account maangegi aur sab data online save hoga.

google-services.json ke baghair app **demo mode** mein chalti hai (sample data, kuch save nahi hota).

## 7. Web pages aur invite links publish karna (GitHub Actions, free)

Invite link ka page, privacy policy aur delete-account page (Play Store ke liye zaroori) Firebase Hosting par jaate hain. Yeh ek dafa ka kaam hai:

1. Firebase console > ⚙️ **Project settings > Service accounts > Generate new private key**. Ek `.json` file download hogi. **Yeh secret hai, kisi ko na bhejen, chat mein bhi nahi.**
2. https://console.cloud.google.com/iam-admin/iam kholen (upar apna kameti project chunen). `firebase-adminsdk-...` wali line par ✏️ dabayen > **Add another role** > `Firebase Admin` > **Save**.
3. GitHub par repo kholen > **Settings > Secrets and variables > Actions > New repository secret**:
   - Naam `FIREBASE_SERVICE_ACCOUNT`, value: download ki hui json file ka sara text.
   - Naam `FIREBASE_PROJECT_ID`, value: aap ka project id (Project settings mein "Project ID", maslan `kameti-1a2b3`).
4. Repo ke **Actions** tab > **Deploy Firebase** > **Run workflow**. Green tick aaye to ho gaya.
5. Check karen: `https://<project-id>.web.app/privacy` khulna chahiye.

Phir `hosting/privacy.html` aur `hosting/delete-account.html` mein `YOUR-EMAIL@example.com` ki jagah apni email likhen aur dobara Run workflow karen.

## 8. Test karna

1. Do phone (ya do Google accounts) lein. Pehle phone par login, nayi committee banayen.
2. Members > kisi member ko **Invite** > **Generate link** > link WhatsApp par doosre phone ko bhejen.
3. Doosra phone: app install, login, link par tap karen (ya app mein upar **Join** icon > link paste).
4. Admin draw kare to doosre phone par wheel khud ghoomna chahiye. Online wala hara nishaan dono taraf dikhna chahiye.

---

## Signing key (zaroori, sambhal kar rakhen)

App ek mustaqil key se sign hoti hai, taake Google login har build par chale. Key project files mein hai: `keys/kameti-upload.jks` aur `keys/key.properties`. Isay kho diya to Play Store par app update nahi ho sakegi. Iski copy apne paas bhi rakhen. Yeh git mein nahi jaati.

Play Store par dalte waqt Google apni "app signing key" bhi deta hai. Uska SHA-1 aur SHA-256 bhi (Play Console > App integrity) Firebase mein Add fingerprint karna hoga, aur SHA-256 `hosting/.well-known/assetlinks.json` mein bhi.

## Developer notes

- Rules tests: `cd rules-test && npm ci && npm test` (Firestore emulator, Java chahiye). GitHub par bhi chalte hain.
- Code: `lib/data/firebase_store.dart` (Firebase), `lib/data/mock_store.dart` (demo), `lib/data/store.dart` (dono ka interface).
- Firestore ka dhaancha `firebase_store.dart` ke upar likha hai.
