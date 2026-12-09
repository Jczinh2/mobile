# Brasil Mobilidade 0.3.0

Aplicativo Flutter para Android e iPhone, em preto e verde, para Teófilo Otoni – MG. O fluxo conectado usa Firebase Authentication por e-mail e senha e Cloud Firestore para sincronizar solicitações, aceite, andamento e histórico de corridas de carro ou moto.

O passageiro informa origem, destino, distância e tempo estimados. O GPS do aparelho registra a posição de embarque. Durante a corrida, o motorista pode compartilhar a posição atual com o passageiro pelo botão na tela. Somente os participantes da corrida podem acessar seus endereços e coordenadas no Firestore.

Distância e tempo são informados pelo passageiro. O valor e os ganhos são estimativas. O aplicativo registra a forma de pagamento escolhida e não processa cobranças. A demonstração local da versão 0.2.0 continua disponível sem conta ou Firebase.

## Configurar Firebase

1. No Firebase Console, habilite **Authentication → E-mail/senha** e crie um banco **Cloud Firestore**.
2. Cadastre o app Android `br.com.brasilmobilidade.brasil_mobilidade` e o app iOS `br.com.brasilmobilidade.brasilMobilidade`.
3. Com a Firebase CLI autenticada no projeto correto, publique as regras e índices com `firebase deploy --only firestore --project ID_DO_PROJETO`.
4. Use o ID do projeto, a chave de API, o ID do app Firebase e o ID do remetente de mensagens nas opções de compilação. Use os valores específicos da plataforma para a chave e o ID do app. Esses valores são de configuração do cliente. Credenciais de serviço do Firebase Admin devem ficar fora do aplicativo e do repositório.

Para habilitar o painel administrativo, crie a conta no Firebase Auth e atribua a custom claim `admin: true` num ambiente confiável, com o Firebase Admin SDK autenticado. Preserve as demais claims da conta. Exemplo para um processo Node com `firebase-admin` instalado e Application Default Credentials configuradas para o projeto:

```js
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');

async function grantAdmin(uid) {
  initializeApp();
  const auth = getAuth();
  const user = await auth.getUser(uid);
  await auth.setCustomUserClaims(uid, { ...user.customClaims, admin: true });
}

grantAdmin(process.argv[2]).catch(error => {
  console.error(error.message);
  process.exitCode = 1;
});
```

Saia e entre novamente para receber a claim. O painel acompanha corridas, valores estimados e tarifas. O cadastro público oferece os perfis passageiro e motorista. O papel do perfil é fixado ao concluir o cadastro.

## Compilar e testar

Use Flutter 3.32.8. A versão 0.3.0 exige Android 6 (API 23) ou iOS 13, no mínimo. Execute `bash scripts/prepare.sh` para gerar os projetos nativos e adicionar as permissões de GPS. Para executar em um aparelho conectado:

```bash
flutter run \
  --dart-define=FIREBASE_PROJECT_ID=... \
  --dart-define=FIREBASE_API_KEY=... \
  --dart-define=FIREBASE_APP_ID=... \
  --dart-define=FIREBASE_SENDER_ID=...
```

```bash
flutter analyze --no-fatal-infos
flutter test
npm ci --prefix scripts/firebase-tests
npx --yes firebase-tools@14.12.1 emulators:exec --only firestore \
  --project demo-brasil-mobilidade "npm test --prefix scripts/firebase-tests"
```

O GitHub Actions analisa, testa, compila e disponibiliza o APK de depuração no artefato **Brasil-Mobilidade-Android**. Configure as variáveis de repositório `FIREBASE_PROJECT_ID`, `FIREBASE_ANDROID_API_KEY`, `FIREBASE_ANDROID_APP_ID` e `FIREBASE_SENDER_ID` para habilitar o modo conectado. Na ausência delas, o APK abre a demonstração.

O Codemagic mantém os workflows Android e iOS. Adicione as mesmas variáveis Android ao workflow correspondente ou, para iOS, use `FIREBASE_IOS_API_KEY` e `FIREBASE_IOS_APP_ID` junto ao ID de projeto e remetente. A compilação iOS exige macOS e Xcode. A distribuição para iPhone requer assinatura e provisionamento da Apple.
