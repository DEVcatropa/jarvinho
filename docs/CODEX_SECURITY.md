# Codex Security como MCP / Codex Security as MCP

**Honesto / Honest:** o Codex Security (`npm install -g @openai/codex-security`)
roda como servidor MCP **local via stdio** (`codex-security --mcp`) ou CLI
(`codex-security scan . --dry-run`, `--json`). Não existe endpoint HTTP
público, e stdio não roda no celular. O comando antigo `codex mcp-server`
foi removido pela OpenAI.

Codex Security runs as a **local stdio** MCP server; there is no public HTTP
endpoint and stdio cannot run on a phone.

## Como conectar no Jarvinho / How to connect in Jarvinho
1. Num computador, instale e autentique: `npm install -g @openai/codex-security`
   (chave `OPENAI_API_KEY`/`CODEX_API_KEY` no ambiente, nunca no app).
2. Exponha-o por uma ponte HTTP MCP sua (HTTPS, token próprio).
3. No Jarvinho: Conectores MCP → preset **Codex Security** → cole a URL
   `https://…/mcp` e o token → **Adicionar e testar** (teste automático lista
   as ferramentas de revisão de segurança).

Sem ponte, use o prompt **"Revisão estilo Codex Security"** da biblioteca de
prompts: revisão com severidade, evidência e correção, usando sua IA.
Scans gastam tokens do modelo; comece com `--dry-run` e limite de tempo.
