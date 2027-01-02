# Segurança do Jarvinho: guia do dono do projeto

Este guia explica, sem jargão, como impedir que alguém coloque código malicioso no Jarvinho e como manter seguras as chaves de API dos usuários.

A ideia geral é simples: **nada entra na branch `main` sem passar por você e pelos robôs de verificação.** Os arquivos em `.github/` já fazem a parte automática. A parte abaixo você precisa ligar na mão, uma vez, depois de criar o repositório no GitHub.

---

## 1. Configurações que você liga no GitHub (passo a passo)

> Os nomes dos botões estão em inglês porque é assim que o GitHub mostra. Se algum nome mudou um pouco, procure algo parecido na mesma página.

### 1.0 Proteja a sua conta primeiro

Se alguém invadir a sua conta, todas as outras proteções caem.

1. Clique na sua foto (canto superior direito) → **Settings**.
2. Menu da esquerda → **Password and authentication**.
3. Em **Two-factor authentication**, clique em **Enable** e use um app autenticador ou uma chave física (passkey). Evite SMS.
4. Guarde os **recovery codes** num lugar seguro, fora do computador.

### 1.1 Proteger a branch `main` (ruleset)

1. No repositório, clique em **Settings** → menu da esquerda **Rules** → **Rulesets**.
2. **New ruleset** → **New branch ruleset**.
3. **Ruleset name:** `main`. **Enforcement status:** `Active`.
4. **Bypass list:** clique em **Add bypass** → escolha **Repository admin** → mude para **For pull requests only**.
   Assim você consegue juntar os seus próprios PRs, mas ninguém (nem você) envia código direto para a `main` sem PR.
5. **Target branches:** **Add target** → **Include default branch**.
6. Marque estas regras:
   - ✅ **Restrict deletions** (ninguém apaga a `main`).
   - ✅ **Require signed commits** (veja 1.2).
   - ✅ **Require a pull request before merging**, e dentro dela:
     - **Required approvals:** `1`
     - ✅ **Dismiss stale pull request approvals when new commits are pushed** (se o autor mudar o código depois da sua aprovação, a aprovação cai)
     - ✅ **Require review from Code Owners** (você, pelo arquivo `.github/CODEOWNERS`)
     - ✅ **Require approval of the most recent reviewable push**
     - ✅ **Require conversation resolution before merging**
   - ✅ **Require status checks to pass**, e dentro dela:
     - ✅ **Require branches to be up to date before merging**
     - **Add checks** → adicione: `analyze-and-test`, `analyze`, `dependency-review` e `gitleaks`.
       (Esses nomes só aparecem depois que os workflows rodarem pela primeira vez. Abra um PR de teste, espere rodar, e volte aqui.)
   - ✅ **Block force pushes** (ninguém reescreve o histórico).
7. **Create**.

Depois, em **Settings** → **General** → seção **Pull Requests**: deixe marcado só **Allow squash merging** e desmarque **Allow merge commits** e **Allow rebase merging**. O GitHub assina sozinho o commit do squash, então os contribuidores não precisam configurar assinatura.

### 1.2 Assinar os seus commits

A regra "Require signed commits" exige que os seus commits tenham uma assinatura digital, que prova que foi você mesmo.

- Commits feitos pelo site do GitHub já saem assinados.
- No seu computador, o jeito mais fácil é usar uma chave SSH:
  1. Gere a chave (se ainda não tiver): `ssh-keygen -t ed25519`
  2. No GitHub: foto → **Settings** → **SSH and GPG keys** → **New SSH key** → em **Key type** escolha **Signing Key** → cole o conteúdo do arquivo `~/.ssh/id_ed25519.pub`.
  3. No terminal:
     ```
     git config --global gpg.format ssh
     git config --global user.signingkey ~/.ssh/id_ed25519.pub
     git config --global commit.gpgsign true
     ```
  Pronto: os commits aparecem com o selo **Verified** no GitHub.

### 1.3 Varredura de segredos, alertas e denúncia privada

1. **Settings** → menu da esquerda **Advanced Security** (em contas antigas: **Code security**).
2. Ligue (**Enable**):
   - **Dependency graph**
   - **Dependabot alerts** e **Dependabot security updates** (o robô avisa e abre PR quando um pacote tem falha conhecida)
   - **Private vulnerability reporting** (permite que alguém te conte uma falha sem expor publicamente; o `SECURITY.md` aponta para isso)
   - **Secret Protection** / **Secret scanning**
   - **Push protection** (bloqueia o envio de um commit que contenha uma chave de API, antes mesmo de ela chegar ao GitHub)
3. Em **Code scanning**, **não** ligue o "Default setup". O projeto já usa o arquivo `.github/workflows/codeql.yml`, e os dois juntos dão conflito.

### 1.4 GitHub Actions (os robôs)

**Settings** → **Actions** → **General**:

1. **Actions permissions:** escolha **Allow DEVcatropa, and select non-DEVcatropa, actions and reusable workflows**.
   - ✅ **Allow actions created by GitHub**
   - Em **Allow specified actions and reusable workflows**, cole:
     ```
     subosito/flutter-action@*, gitleaks/gitleaks-action@*, ossf/scorecard-action@*
     ```
   - ✅ **Require actions to be pinned to a full-length commit SHA** (se a opção aparecer). Os workflows já estão assim.
2. **Approval for running fork pull request workflows from contributors:** escolha **Require approval for all external contributors**.
   O mínimo aceitável é **Require approval for first-time contributors**. Assim, o código de um estranho só roda nos robôs depois que você olhar o PR e clicar em **Approve and run**.
3. **Workflow permissions:** escolha **Read repository contents and packages permissions** e **desmarque** **Allow GitHub Actions to create and approve pull requests**.
4. **Save**.

### 1.5 Conferir

Depois de tudo, abra **Security** → **Overview** do repositório. Em até uma semana o **OpenSSF Scorecard** mostra uma nota de 0 a 10 e diz o que ainda falta.

---

## 2. Regras de segurança dentro do app

Estas regras valem para todo código que entrar no Jarvinho. Na revisão de PR, confira se nenhuma foi quebrada.

1. **Chaves só no cofre do celular.** Chaves de API e o token do GitHub ficam **apenas** no `flutter_secure_storage`. Nunca em `SharedPreferences`, arquivo, banco de dados, código-fonte ou variável global que sobreviva ao app fechar.
2. **Chaves nunca aparecem em log.** Nada de `print`, `debugPrint`, `log` ou mensagem de erro com a chave ou com o cabeçalho que a carrega (`Authorization`, `x-api-key`). Erros de rede mostram só o código de status.
3. **Só HTTPS.** Toda chamada de rede usa `https://`. A única exceção é o **Ollama na rede local**, e só quando o usuário liga isso de propósito numa opção clara ("Permitir conexão sem criptografia na minha rede Wi-Fi"), com o endereço que ele mesmo digitou (por exemplo `http://192.168.0.10:11434`). O app recusa `http://` para qualquer endereço que não seja de rede local (`192.168.x.x`, `10.x.x.x`, `172.16.x.x` a `172.31.x.x`).
4. **Lista fechada de endereços (allowlist).** O app só conversa com os
   servidores fixos de `lib/core/net/host_allowlist.dart` (provedores de IA,
   `api.github.com`, pacotes de idioma, Observatory, presets MCP e as fontes
   do Sentinel — cada um com o motivo no código), com o endereço que o
   usuário digitou (Ollama/servidor compatível) e com servidores MCP que
   tenham **pelo menos uma ferramenta ativada** — servidor MCP desativado
   sai da lista e perde o alcance de rede. Regras zero-trust: host fixo só
   HTTPS na porta 443, credencial embutida na URL (`user:pass@host`) é
   recusada sempre, e redirecionamentos são seguidos pelo próprio cliente
   da allowlist revalidando cada salto e removendo cabeçalhos de
   credencial ao trocar de host — um servidor permitido não consegue
   desviar a requisição (nem a chave) para outro lugar. `github.com` em
   geral **não** está na lista: a atualização usa um cliente separado,
   preso ao caminho exato da release deste projeto
   (`docs/SAFE_UPDATES.md`).

   Qualquer endereço novo exige um PR que mude essa lista e explique o motivo. Cada chave vai **só** para o seu próprio provedor (a chave da Anthropic nunca vai para a OpenAI, e o token do GitHub só vai para `api.github.com`).
5. **Token do GitHub só de leitura.** O app pede um token *fine-grained* com permissão apenas de leitura, e só dos repositórios escolhidos.
6. **Plugins futuros: só "fichas de configuração", nunca código.** Quando existirem plugins (Jira, Vercel, Sentry...), eles serão arquivos declarativos (por exemplo JSON) que dizem "qual endereço chamar e o que mostrar". O app **nunca** baixa e executa código de fora: nada de `eval`, scripts remotos ou pacotes carregados em tempo de execução. Cada plugin declara os endereços que usa, esses endereços passam pela allowlist, e o usuário aprova antes de ativar.
7. **O que a IA responde é só texto.** A resposta da IA nunca vira comando, link aberto automaticamente ou ação sem o usuário tocar num botão.

---

## 3. Como revisar um PR com segurança

Antes de aprovar, abra a aba **Files changed** e procure estes sinais de alerta:

| Sinal | Por que é perigoso | O que fazer |
|---|---|---|
| Mudou `pubspec.yaml` ou `pubspec.lock` | Um pacote novo roda código no app e no computador de quem compila. Um pacote trocado pode ser falso. | Pergunte por que precisa. Abra a página do pacote em pub.dev: tem editor verificado (selo azul), muitos downloads, código no GitHub? Se o `.lock` mudou sem o `pubspec.yaml` mudar, desconfie. O robô *Dependency review* também comenta. |
| Endereço novo (`http`, `https`, `Uri.parse`, IP) | Pode mandar as chaves do usuário para um servidor de terceiros. | Todo endereço novo precisa estar na allowlist e ter motivo. Busque no diff por `http`. |
| Código estranho ou ilegível | Atacantes escondem coisas em texto codificado (base64, hex), listas enormes de números ou linhas gigantes. | Não aprove código que você não entende. Peça o código-fonte original ou uma explicação. |
| Mudança em `android/`, arquivos `.gradle`, `.kts`, `build.gradle` | O Gradle roda código no computador de quem compila e pode alterar o app final. | Só aceite se o PR for *sobre* isso. Desconfie de `repositories {}` novos, downloads e plugins de Gradle. |
| Mudança em `.github/` | Pode desligar os robôs de segurança ou roubar segredos. | Leia linha por linha. Nunca aceite `pull_request_target`, `uses:` sem SHA completo ou permissões de escrita novas. |
| Scripts novos (`.sh`, `.py`, `.bat`, `Makefile`, `build.yaml`, `tool/`) | Rodam no computador de quem desenvolve. | Pergunte para que servem. |
| Novas permissões no `AndroidManifest.xml` | Câmera, contatos, SMS e localização não fazem parte do Jarvinho. | Recuse se não tiver relação clara com a funcionalidade. |
| `print`/`log` perto de chave ou token | Vaza a chave em log. | Peça para remover. |
| PR enorme ou que mistura várias coisas | É fácil esconder uma linha ruim no meio de mil. | Peça para dividir. |
| Conta nova, sem histórico, com pressa | Pode ser um ataque de "engenharia social". | Pressa não é motivo para pular revisão. |

Regras de ouro:

- **Na dúvida, não junte.** Pedir mudança não ofende ninguém.
- Só clique em **Approve and run** nos robôs depois de ler o PR.
- Nunca rode no seu computador o código de um PR que você ainda não leu.
- Os robôs (CI, CodeQL, Dependency review, gitleaks) ajudam, mas **não substituem** a sua leitura.

---

## 4. Ameaças e o que bloqueia cada uma

| Ameaça | O que bloqueia |
|---|---|
| Alguém envia código direto para a `main` | Ruleset: PR obrigatório, *Block force pushes*, *Restrict deletions* |
| PR malicioso aprovado sem revisão | *Require review from Code Owners* + CODEOWNERS + checklist do PR |
| Autor muda o código depois da aprovação | *Dismiss stale approvals* + *Require approval of the most recent push* |
| Pacote com falha conhecida ou pacote falso | Dependency review (bloqueia o PR), Dependabot alerts, `--enforce-lockfile` no CI, revisão do `pubspec` |
| Pacote legítimo que é sequestrado numa versão nova | `pubspec.lock` versionado + `--enforce-lockfile`; atualizações só por PR do Dependabot, revisadas |
| Ação do GitHub Actions trocada por versão maliciosa | Todas as ações presas por SHA completo; lista de ações permitidas; Dependabot atualiza com PR |
| PR de fork roubando segredos nos robôs | Sem `pull_request_target`; `permissions: read-all`; `persist-credentials: false`; aprovação manual para contribuidores externos |
| Robôs com poder de escrita no repositório | *Workflow permissions* só leitura; Actions não podem aprovar PRs |
| Chave de API commitada por engano | Push protection (bloqueia antes), secret scanning e gitleaks (avisam depois) |
| Chave do usuário enviada para servidor estranho | Allowlist de endereços, revisão de URLs novas, regra "cada chave só para o seu provedor" |
| Chave vazando em log ou no armazenamento | Regra `flutter_secure_storage` + nunca logar chaves; revisão de `print`/`log` |
| Espionagem da conexão | Só HTTPS; HTTP apenas para Ollama na rede local com opção explícita |
| Plugin executando código remoto | Plugins só declarativos, sem execução de código, endereços na allowlist |
| Falha no workflow (ex.: injeção de script) | CodeQL analisando os workflows |
| Mudança maliciosa no build Android | CODEOWNERS em `android/`, revisão de Gradle |
| Commit fingindo ser seu | *Require signed commits* |
| Sua conta invadida | 2FA com app ou passkey |
| Falha descoberta e divulgada em público antes da correção | `SECURITY.md` + *Private vulnerability reporting* |
| Configurações de segurança desligadas aos poucos | OpenSSF Scorecard semanal mostra a nota e o que falta |

---

## Por que não tem "CodeQL para Dart"?

O CodeQL, o scanner de código do GitHub, **não suporta Dart** (ele cobre C/C++, C#, Go, Java/Kotlin, JavaScript/TypeScript, Python, Ruby, Rust, Swift e os próprios workflows do GitHub Actions). Por isso:

- o `codeql.yml` analisa os **workflows** do repositório, que é onde ataques de cadeia de suprimentos costumam acontecer;
- o código Dart é verificado pelo `flutter analyze` no CI;
- os pacotes Dart são verificados pelo *Dependency review* e pelo Dependabot, que conhecem o ecossistema `pub`.
