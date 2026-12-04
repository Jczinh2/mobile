# Brasil Mobilidade 0.2.0

Protótipo local Flutter, preto e verde, Teófilo Otoni – MG. Passageiro, motorista e administrador no mesmo aplicativo. Corridas, tarifas e ganhos simulados. Sem servidor, autenticação, GPS, pagamentos ou persistência. Não utilizar comercialmente.

## Pelo celular: GitHub e Codemagic

1. Extraia o ZIP. Abra seu repositório GitHub e use Add file > Upload files (no Chrome, versão para computador se necessário). Envie os arquivos e pastas extraídos, não apenas o ZIP. Preserve `lib/main.dart` e `scripts/prepare.sh` nos respectivos diretórios. `codemagic.yaml` e `pubspec.yaml` devem ficar na raiz. Confirme o commit. Se o seletor do celular não aceitar pastas, crie os arquivos com seus caminhos pelo editor web do GitHub.
2. Entre em https://codemagic.io/ e conecte sua conta GitHub, autorizando o repositório. Adicione o aplicativo/repositório. Escolha a configuração YAML.
3. Execute o workflow `android-demo` na branch main. Quando terminar com sucesso, baixe `app-debug.apk` em Artifacts e instale no Android (autorize a instalação pelo navegador se necessário). APK de teste, não para publicação.
4. O workflow `ios-demo` compila sem assinatura e gera um ZIP de Runner.app. Não é instalável no iPhone. Para TestFlight/App Store é necessário Apple Developer, identificador exclusivo, certificados/perfis e configuração de assinatura e publicação no Codemagic. Não envie chaves ou senhas ao GitHub.

## Compilação local

Com Flutter instalado: `bash scripts/prepare.sh`, `flutter analyze`, `flutter build apk --debug`. Para iOS, macOS com Xcode é necessário.

As pastas nativas Android/iOS são geradas na compilação pelo script. O código foi reaproveitado da versão 0.1.0. A configuração não foi executada neste ambiente (sem SDK Flutter nem acesso de compilação Codemagic). A disponibilidade de máquinas e custos depende da conta.
