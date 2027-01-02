# Security MCP connectors / Conectores MCP de segurança

Jarvinho ships presets for three security services. What each one really
is, and what it cannot do, is written plainly below — no marketing.

## Malwarebytes — public MCP, no account, no key

- Endpoint (prefilled): `https://scamguard.malwarebytes.com/claude/mcp`
- Tools: `reputation-check_link`, `reputation-check_email`,
  `reputation-check_phone`, `reputation-scan_all`, `reputation-whois`,
  `reputation-report`.
- It checks links, emails, phone numbers and domains against
  Malwarebytes threat intelligence before you click, call or reply.
- Honest limit: it is **not** device protection. Nothing scans, cleans
  or monitors your phone. `reputation-report` sends a report outward
  to Malwarebytes, so use it only for real scams.

## PrivacyHawk — public MCP, account + OAuth sign-in

- Endpoint (prefilled): `https://ai.privacyhawk.com/mcp`
- It shows which companies hold your personal data, your Privacy
  Score, and can ask companies to delete your data.
- It needs a PrivacyHawk account and OAuth sign-in (Google or Apple —
  the same method used to create the account; the other method opens
  a different, empty account).
- Honest limit: Jarvinho has no OAuth sign-in window yet. The preset
  prefills the address and the automatic test runs, but the server
  answers 401 until an OAuth access token is pasted in the token
  field. Never paste your password anywhere.

## Daybreak — OpenAI cyber defense, local only

- Daybreak is OpenAI's cyber-defense program and Codex plugin
  (security scans, findings, fixes for your own repository), with
  trusted-access approval for its frontier cyber models.
- Its MCP server runs **locally over stdio** on a computer
  (`launch_codex_security_mcp`). There is **no public HTTP endpoint**,
  and stdio servers cannot run on a phone.
- The preset is therefore a template: if you run your own HTTP bridge
  to Daybreak/Codex Security, paste the bridge address and its token,
  then tap "add and test". Without a bridge, it cannot connect.

---

## Em português

### Malwarebytes — MCP público, sem conta e sem chave

- Endereço (já preenchido): `https://scamguard.malwarebytes.com/claude/mcp`
- Ferramentas: conferir link, e-mail, telefone e domínio, varredura
  completa, whois e denúncia.
- Confere se algo é conhecido por golpes ou phishing antes de você
  clicar, ligar ou responder.
- Limite honesto: **não** é proteção do aparelho. Nada escaneia, limpa
  ou monitora seu celular. A denúncia envia um relatório para o
  Malwarebytes; use só para golpes reais.

### PrivacyHawk — MCP público, conta + login OAuth

- Endereço (já preenchido): `https://ai.privacyhawk.com/mcp`
- Mostra quais empresas têm seus dados pessoais, seu Privacy Score, e
  pode pedir que empresas apaguem seus dados.
- Precisa de conta PrivacyHawk com login OAuth (Google ou Apple — o
  mesmo método usado para criar a conta; o outro abre uma conta
  diferente e vazia).
- Limite honesto: o Jarvinho ainda não tem janela de login OAuth. O
  preset preenche o endereço e o teste automático roda, mas o servidor
  responde 401 até um token de acesso OAuth ser colado no campo de
  token. Nunca cole sua senha em lugar nenhum.

### Daybreak — defesa cibernética da OpenAI, só local

- O Daybreak é o programa de defesa cibernética da OpenAI e plugin do
  Codex (varreduras de segurança, achados e correções no seu próprio
  repositório), com acesso aprovado para os modelos cyber de ponta.
- O servidor MCP dele roda **localmente via stdio** num computador.
  **Não há endereço HTTP público**, e servidor stdio não roda no
  celular.
- Por isso o preset é um modelo: se você roda sua própria ponte HTTP
  para o Daybreak/Codex Security, cole o endereço da ponte e o token
  e toque em "adicionar e testar". Sem ponte, não conecta.
