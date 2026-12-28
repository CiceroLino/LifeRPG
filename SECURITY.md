# Security Policy

## Supported Versions

LifeRPG ainda não mantém múltiplas linhas de release. Correções de segurança são aplicadas na branch principal e, quando houver releases públicas, na versão mais recente.

| Branch or version | Security support |
| --- | --- |
| `main` | Supported |
| Latest public release | Supported |
| Older snapshots, forks or local builds | Best effort |

## Reporting a Vulnerability

Relate vulnerabilidades abrindo uma issue privada ou, se isso não estiver disponível, uma issue pública com o mínimo de detalhe necessário para iniciar contato. Evite publicar payloads completos, dados pessoais, arquivos de banco ou passos exploráveis em ambientes reais.

Inclua, quando possível:

- Versão, commit ou branch afetada.
- Plataforma afetada, como Android, iOS, web, Linux, Windows ou macOS.
- Resumo do impacto.
- Passos de reprodução em ambiente local ou dados anonimizados.
- Evidências relevantes, como logs sem segredos.

## Handling

O objetivo é confirmar o recebimento em até 7 dias. Se a vulnerabilidade for válida, a correção deve priorizar preservação de dados locais do usuário e compatibilidade com backups existentes.

Quando uma correção estiver disponível, o reporte público deve descrever impacto, versões afetadas e orientação de atualização sem divulgar detalhes exploráveis desnecessários.

## Dependency verification

`python3 tool/security_audit.py` queries OSV for every resolved hosted Pub package, the Gradle wrapper and the Android build plugins. After resolving the Android graph, pass `--gradle-report build/security/android-dependencies.txt` to include Maven. Network errors, unmapped build plugins and incomplete inventories fail the gate. CI pins Flutter 3.47.9 and action revisions, runs isolated tests, builds the declared platforms and executes the Web startup smoke.

OSV does not cover the SDK itself, the native libraries or the Web assets. Review these by hand:

- **Flutter/Dart SDK.** Flutter 3.47.9 ships Dart 3.13.7, which fixes [GHSA-frr6-h895-5pxp](https://github.com/dart-lang/sdk/security/advisories/GHSA-frr6-h895-5pxp) (TLS interception through compromised intermediate certificates). `pubspec.yaml` refuses older SDKs, because an app built with one stays exposed.
- **Gradle 8.14.9** is pinned with the official distribution SHA-256. See the upstream [release notes](https://docs.gradle.org/8.14.9/release-notes.html).
- **Kotlin Gradle plugin 2.4.20** fixes CVE-2026-53914. **Guava 33.7.2-android** is a constraint in `android/app/build.gradle.kts`, because media3 still asks for a version affected by CVE-2026-102554. Remove it when media3 catches up.
- **SQLite.** The `sqlite3` package 3.9.4 provides SQLite 3.55.0; Web uses the matching release asset with a rebuilt sqflite worker. The generator's default still fetches an older WASM, so updating only its worker is insufficient. Compare the recorded hashes and run the Web smoke whenever changing either file. Android and iOS use the SQLite of the operating system.
- **PDFium** is revision `chromium/8125`, downloaded by the upstream package with a pinned SHA-256. PDFium CVEs fixed after that revision have no packaged fix yet; they are listed in the native inventory. Until a newer package exists, open only PDFs from sources you trust.

Native inventory: `docs/security/native-components.json`. Local validation on Linux cannot establish macOS/iOS/Windows runtime behavior or release signing.

## Scope details

Estão no escopo:

- Vazamento ou corrupção de dados locais do usuário.
- Falhas em backup, restore, importação ou exportação.
- Problemas com arquivos importados, como PDFs e áudios.
- Exposição indevida por notificações, storage local ou permissões de plataforma.

Fora de escopo:

- Problemas que exigem acesso físico completo ao dispositivo desbloqueado sem outro impacto demonstrável.
- Vulnerabilidades em dependências sem impacto reproduzível no LifeRPG.
- Relatos sem informação suficiente para reprodução ou triagem.
