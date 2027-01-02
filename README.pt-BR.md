<p align="center">
  <img src="docs/brand/jarvinho-wordmark.svg" width="520" alt="Jarvinho: logo do robô piscando com o nome jarvinho estilizado">
</p>

<p align="center">
  <b>Um assistente de voz open source para quem programa — e para quem está começando.</b><br>
  <a href="https://github.com/DEVcatropa/jarvinho/releases/latest">Baixar</a> ·
  <a href="https://devcatropa.github.io/jarvinho/">Site</a> ·
  <a href="https://devcatropa.github.io/jarvinho/app/">Usar no navegador</a> ·
  <a href="https://github.com/DEVcatropa/jarvinho/discussions">Discussões</a>
</p>

<p align="center">
  <a href="README.md">English</a> · <b>Português (Brasil)</b>
</p>

Converse com a IA que você escolher e acompanhe seus projetos de
qualquer lugar. Pergunte "meu build passou?", "o que tem no PR novo?"
ou "explica esse código em palavras simples" — e ouça a resposta.
**Traga sua própria IA:** o Jarvinho não tem servidor nem conta; suas
chaves de API ficam só no seu aparelho.

Ao abrir, um menu inicial mostra tudo o que ele faz, um toque cada:
conversa, código em palavras simples, GitHub, comparar modelos,
biblioteca de prompts, entrevista, fotografar código, equipe de
robôs, Laboratório de Defesa, guia para iniciantes, configurar uma
IA, conectores MCP, **Task execution** e **Sentinel**. Versão atual:
**v0.6.0** (Sentinel + execução real verificada); as proteções
P0/P1 do backlog abaixo já estão na `main` para a próxima versão.
Um [robô de documentação](docs/DOCS_ROBOT.md) atualiza esta página
e os prints conforme os recursos entram.

<p align="center">
  <img src="docs/screenshots/home-menu.svg" width="340" alt="Print do menu inicial: todos os recursos a um toque, incluindo Task execution e Sentinel">
  <img src="docs/screenshots/demo.svg" width="220" alt="Demonstração: conversa, configurações, painel do GitHub e conversa em japonês">
</p>

<sub>Print do menu renderizado a partir dos rótulos/ordem atuais do
app (`python3 tool/generate_previews.py`); a demonstração alterna
capturas reais.</sub>

> 🚧 Em estágio inicial, em desenvolvimento ativo. Contribuições são
> muito bem-vindas — veja [Contribuir](#contribuir) e as
> [good first issues](https://github.com/DEVcatropa/jarvinho/labels/good%20first%20issue).

## Recursos

### Conversa e voz

- 💬 Converse com sua IA por texto ou voz; o histórico fica salvo no
  aparelho, e as respostas podem ser copiadas ou geradas de novo.
- 🎙️ Voz para texto e texto para voz com as vozes do próprio aparelho,
  sem custo, no idioma do aplicativo. As respostas são faladas frase a
  frase, na velocidade que você escolher.
- 🗣️ **Comandos de voz** em português ou inglês são executados em vez
  de enviados como mensagem — qualquer coisa mais longa é ditada
  normalmente:
  - "abre o guia" / "open guide" · "abre as configurações" / "open settings"
  - "explica esse erro" / "explain this error" · "explica esse código" / "explain this code"
  - "compara os modelos" / "compare the models"
  - "abre a biblioteca de prompts" / "open the prompt library" · "usa o prompt revisão de código" / "use the prompt code review"
  - "abre a câmera" / "open the camera" · "abre a equipe de robôs" / "open the robot team"
  - "abre o laboratório" / "open lab" · "inicia a entrevista" / "start an interview"
  - "resume o PR 28" / "summarize PR 28" · "verifica os builds" / "check the builds"
  - "apaga o histórico" / "clear the history" · "regenera a resposta" / "regenerate the answer" · "para de falar" / "stop speaking"

### Traga sua própria IA — sim, as IAs já funcionam

O Jarvinho já conversa com IAs de verdade hoje. Escolha uma, cole sua
chave **uma vez** no assistente guiado ("quero configurar uma IA") e
comece a conversar — o Jarvinho testa a chave, salva e seleciona o
provedor e o modelo por você. Sem chave? O **modo demo** e um modelo
local pelo **[Ollama](https://ollama.com)** funcionam sem chave
nenhuma. Guia completo em linguagem simples:
[docs/AI_PROVIDERS.md](docs/AI_PROVIDERS.md).

- 🔌 **DeepSeek** (sugerido primeiro no assistente de configuração:
  barato, com créditos grátis ao criar a conta — continua sendo sua
  própria chave, colada uma vez), **Anthropic (Claude)**, **OpenAI**,
  **Google Gemini**, qualquer
  servidor **compatível com OpenAI** (OpenRouter, LM Studio, Groq…), um
  modelo local pelo **Ollama**, ou o **modo demo**, sem chave nenhuma.
  O modelo é escolha sua.
- ⚖️ **Comparar modelos:** pergunte o mesmo a todas as IAs configuradas
  e escolha a resposta que preferir.
- 🤖 **Equipe de robôs (orquestrador):** um coordenador planeja, um
  especialista executa e um verificador confere, distribuindo o
  trabalho entre suas IAs, rotacionando/alternando entre chaves e
  provedores, e aprendendo qual vai melhor em cada tarefa.
- 🔒 Suas chaves ficam só no seu aparelho, em armazenamento seguro. O
  Jarvinho não tem servidor nem conta; as mensagens vão direto para o
  provedor que você escolheu (ou para lugar nenhum, com Ollama/demo).

### Ferramentas para quem programa

- 🐙 **Painel do GitHub:** pull requests abertos e o último build do
  Actions dos repositórios que você escolher. Toque num PR para um
  resumo feito pela IA — título, arquivos alterados, o que o diff faz
  — na tela e em voz alta. Builds que falharam aparecem com uma
  explicação da IA sobre o motivo provável.
- 🐛 **Explicar erro:** cole um stack trace e o Jarvinho detecta e
  oferece uma explicação simples: causa, onde olhar, como corrigir.
- 📷 **Código pela câmera:** fotografe código e pergunte a uma IA com
  visão sobre ele.
- 📚 **Biblioteca de prompts:** prompts prontos de desenvolvimento e
  segurança, mais os seus prompts salvos.
- 🎤 **Treino de entrevista:** escolha tema e nível, responda por texto
  ou voz, receba correção e nota a cada resposta e um resumo no fim.
- 🧑‍💻 **Muitas linguagens de programação:** detecta e explica código
  moderno e bancário/empresarial — Python, Java, JavaScript/TypeScript,
  COBOL (incl. CICS), C/C++/C#, Go, Rust, PHP, Ruby, Kotlin, Swift,
  Dart, SQL, PL/I, RPG/ILE, ABAP, JCL, DB2 e mais — com tradução/
  modernização em palavras simples e glossário bancário.
- 🧠 **Memória local:** o Jarvinho lembra preferências, projetos e
  notas técnicas só no aparelho, busca o que é relevante e substitui
  fatos contraditos em vez de acumular.
- 🌐 **Tradutor em tempo real** (voz/texto, modo conversa) e
  **calculadora segura** (voz/texto, explicação passo a passo em
  palavras simples, sem `eval`).
- 🔄 **Checagem gratuita de atualização:** o Jarvinho consulta as
  Releases do GitHub e oferece a versão nova; o SHA-256 do APK é
  conferido contra o `.sha256` publicado antes de qualquer instalação
  ([docs/SAFE_UPDATES.md](docs/SAFE_UPDATES.md)).

### Conectores MCP

- 🔌 **Loop de ferramentas MCP na conversa:** o modelo pode chamar
  ferramentas de servidores MCP que **você** ativar — permissão por
  ferramenta, resultados tratados como dados não confiáveis que nunca
  autorizam uma ação, limites de tamanho/tempo.
- 🔎 **Preset Firecrawl:** pesquisa na internet dentro do Jarvinho com
  fontes/links numerados; resultados úteis salvos na memória local;
  limites de domínio e de chamadas por dia, sua chave só como token
  Bearer, nunca em URL.
- 🛡️ **Presets de segurança:** checagem de golpes/phishing do
  Malwarebytes (direta, sem chave), remoção de dados do PrivacyHawk
  (precisa do seu token OAuth do PrivacyHawk — ainda sem janela de
  login OAuth no app) e modelos de ponte para Daybreak e Codex
  Security (rodam como servidores stdio locais, então precisam da sua
  ponte HTTP; stdio não roda no celular).
  Detalhes: [docs/SECURITY_MCP.md](docs/SECURITY_MCP.md).

### Para iniciantes

- 👋 **Boas-vindas na primeira abertura e guia para iniciantes**,
  reabrível quando quiser (botão **?**, Configurações ou "abre o
  guia"): o que o aplicativo faz, cada aba e recurso, o que significam
  IA/provedor/chave de API, os comandos de voz e um glossário (PR,
  build, CI, token, repositório) — tudo em palavras simples.
- 🗨️ **Código explicado em palavras simples:** cole código, fotografe
  ou dite e diga "explica esse código". A resposta usa palavras do dia
  a dia: o que ele faz, o que pede/precisa, o que você pode fazer
  depois e as palavras difíceis explicadas — falada em voz alta quando
  a voz está ligada.
- 🌱 **Modo iniciante** (ligado por padrão) mantém todas as respostas
  simples e explica termos técnicos; desligue nas Configurações para
  respostas curtas e técnicas.
- 🪟 Não programa e usa Windows? Veja [docs/WINDOWS.md](docs/WINDOWS.md):
  baixar, a tela do SmartScreen e a primeira configuração, passo a passo.

### Segurança, de forma defensiva

- 🔎 **Checagem de segurança:** o botão de escudo checa um site seu ou
  que você pode testar (só cabeçalhos públicos, pelo HTTP Observatory
  da Mozilla), ou pergunta sobre seu sistema, computador ou celular, e
  mostra como corrigir cada ponto fraco.
- 🛡️ **Base de conhecimento de segurança offline:** trechos da OWASP,
  de publicações do NIST, do MITRE ATT&CK, da LGPD e de um guia de
  hacking ético, buscados no seu aparelho, para a IA ensinar os passos
  e citar a fonte. [Fontes e licenças](assets/knowledge/README.md)
- 🧪 **Aba Laboratório de Defesa:** treino defensivo e autorizado dentro
  do aplicativo — aceite de uso guardado no aparelho, só dados
  sintéticos, simulação abstrata de padrões de vulnerabilidade que
  nunca executa payloads, checagem de isolamento e lista de auditoria.
  Vai rodar um laboratório completo seu?
  [docs/SECURITY_LAB.md](docs/SECURITY_LAB.md) descreve a arquitetura:
  uma borda HTTPS (só portas 80/443), rede interna isolada sem saída
  para a internet, OAuth2/OIDC com MFA, aceite de uso e auditoria, só
  dados sintéticos.

- 🛡️ **Sentinel (guardião da cadeia de suprimentos):** inventaria as
  dependências dos lockfiles comuns, exporta SBOM (CycloneDX/SPDX),
  consulta OSV, CISA KEV e ENISA EUVD, sinaliza pacotes maliciosos/
  typosquatting/abandonados e prioriza pelo risco real — explorado
  conhecido e código realmente em uso primeiro ("18 conhecidos, 3
  afetam código em uso, 1 explorado conhecido"). Propõe correções
  comprovadas com evidência e plano de rechecagem, mas **nunca aplica
  nada sem sua autorização explícita**. O conhecimento vem só de
  fontes oficiais verificadas, registradas com fonte/data/versão;
  conteúdo externo é dado e nunca muda instruções nem permissões.
  [docs/SENTINEL.md](docs/SENTINEL.md) ·
  [docs/SENTINEL_KNOWLEDGE.md](docs/SENTINEL_KNOWLEDGE.md)
- ✅ **Task execution (execução verificada e supervisionada):** planeja,
  lê arquivos reais dentro de um workspace confinado e só muda código
  por patch estruturado que você aprova a partir de um diff real —
  revalidado por conteúdo exato antes de escrever e conferido por
  hash depois. Cancelar/timeout mata o processo de verdade. Toda
  execução termina em estado explícito (aprovado / rejeitado / não
  executado / timeout / inconclusivo) baseado em evidência, nunca na
  palavra do modelo.
- 🔐 **Permissões negadas por padrão** por operação
  (ler/escrever/apagar/executar/rede — uma concessão nunca implica
  outra), confinamento contra symlink/path traversal, lista de
  variáveis de ambiente permitidas para segredos do host nunca
  vazarem para comandos, **proteção contra replay** (a mesma operação
  sensível pedida duas vezes é recusada, mesmo após reiniciar),
  **auditoria de permissões** com revogar/restaurar em um toque,
  **recuperação** de tarefa interrompida que nunca reexecuta passos
  verificados nem restaura permissões, isolamento por tarefa e um
  [modelo de ameaças](docs/THREAT_MODEL.md) escrito.

- 📊 **Desempenho de defesa, com evidências:** o gráfico abaixo conta
  os casos de teste de segurança que realmente existem neste
  repositório, por área — números reais e reproduzíveis, gerados por
  `tool/generate_previews.py`, nunca uma porcentagem de defesa
  inventada. Simulação de ataque só no Laboratório de Defesa
  autorizado, contra o seu próprio ambiente de testes.

  ![Gráfico de desempenho de defesa: casos de teste de segurança por área](docs/screenshots/defense-performance.svg)

### Idiomas e privacidade

- 🌍 Seis idiomas embutidos (English, Português (Brasil), Español,
  Français, 日本語, 中文), seguindo o idioma do sistema ou sua escolha
  nas Configurações. Outros idiomas baixam como
  [pacotes de idioma](l10n_packs/README.md) — JSON simples, validado
  com rigor, nunca código (pacotes em alemão e hindi incluídos).
- 🔒 Chaves de API e o token do GitHub ficam só no seu aparelho, em
  armazenamento seguro. Não há servidor próprio. O acesso à rede passa
  por uma lista de hosts permitidos; HTTP sem criptografia só é
  permitido para um servidor de IA na sua rede local que você ativar.

<p>
  <img src="docs/screenshots/chat-pt-BR.png" width="220" alt="Tela de conversa em português">
  <img src="docs/screenshots/settings-pt-BR.png" width="220" alt="Tela de configurações em português">
  <img src="docs/screenshots/chat-ja.png" width="220" alt="Tela de conversa em japonês">
</p>

## Baixar

- **Android:** o APK mais recente na
  [página de Releases](https://github.com/DEVcatropa/jarvinho/releases/latest),
  com um arquivo `.sha256` para conferir o download. As versões
  iniciais são assinadas com chave de desenvolvimento, então o Android
  vai pedir permissão para instalar pelo navegador ou gerenciador de
  arquivos.
- **iPhone ou navegador:** abra
  [devcatropa.github.io/jarvinho/app](https://devcatropa.github.io/jarvinho/app/)
  no Safari e toque em Compartilhar → Adicionar à Tela de Início. Veja
  [docs/IOS.md](docs/IOS.md).
- **Windows:** veja o [docs/WINDOWS.md](docs/WINDOWS.md) em linguagem
  simples (baixar, SmartScreen, primeira configuração e a opção pelo
  navegador).

## Primeiros passos

Fale ou toque **"quero configurar uma IA"** (ou abra
**Configurações**): o assistente guiado detecta um modelo local do
Ollama, oferece o modo demo na hora, ou abre a página de chaves do
provedor para você colar sua chave uma vez — o Jarvinho testa, salva
no seu aparelho e seleciona o modelo. O DeepSeek
é sugerido primeiro porque é barato e dá créditos grátis ao criar a
conta, então você começa sem caçar chave — crie a sua em
[platform.deepseek.com](https://platform.deepseek.com/api_keys) e cole
uma vez. Ou escolha outro provedor de IA e cole a chave dele — ou
fique no modo demo para conhecer primeiro. Para o Ollama,
informe o endereço do seu computador, por exemplo
`http://192.168.0.10:11434`. (Na versão web, o Ollama precisa permitir
a origem da página pelo `OLLAMA_ORIGINS`.)

### Compilar do código-fonte

Você precisa do [Flutter](https://docs.flutter.dev/get-started/install).

```bash
git clone https://github.com/DEVcatropa/jarvinho.git
cd jarvinho
flutter pub get
flutter run -d chrome     # ou: -d windows, ou um aparelho Android
flutter analyze           # análise estática
flutter test              # testes unitários
```

No Windows, compilar o aplicativo desktop exige o **Modo de
Desenvolvedor** ligado (Configurações → Sistema → Para
desenvolvedores), porque os plugins do Flutter usam links simbólicos.

**Tecnologias:** Flutter, Dart, `speech_to_text`, `flutter_tts`,
`flutter_secure_storage`, `image_picker`, `http`.

## Contribuir

Contribuições em português ou inglês são bem-vindas — código,
traduções, documentação, testes em aparelhos reais e ideias. Bons
pontos de partida:

- Issues com a etiqueta
  [good first issue](https://github.com/DEVcatropa/jarvinho/labels/good%20first%20issue).
- **Adicionar um provedor de IA:** implemente `LlmProvider` em
  `lib/core/llm/`.
- **Adicionar um idioma:** copie as chaves de `lib/l10n/app_en.arb`
  para um pacote em `l10n_packs/` — veja
  [l10n_packs/README.md](l10n_packs/README.md).
- Melhorar o guia para iniciantes, a documentação ou este README.

Leia antes o [CONTRIBUTING.md](CONTRIBUTING.md) (PRs pequenos, rode
`flutter analyze` e `flutter test`, nunca envie chaves) e reporte
problemas de segurança de forma privada, como descrito no
[SECURITY.md](SECURITY.md). Não sabe por onde começar? Abra uma
[discussão](https://github.com/DEVcatropa/jarvinho/discussions) e pergunte.

## Roteiro

- [x] Conversa, voz, escolha de provedor, painel do GitHub
- [x] Resumos de PR, alertas de build, comparação de modelos, biblioteca de prompts
- [x] Treino de entrevista, código pela câmera, equipe de robôs
- [x] Comandos de voz ligados a todos os recursos
- [x] Guia para iniciantes, código em palavras simples, guia do Windows
- [x] Aba Laboratório de Defesa e arquitetura defensiva de laboratório
- [x] Conectores MCP + loop de ferramentas, pesquisa Firecrawl, presets de segurança
- [x] Linguagens (modernas + bancárias), memória local, tradutor, calculadora
- [x] Sentinel guardião da cadeia de suprimentos + Knowledge Engine (v0.6.0)
- [x] Execução verificada de tarefas, permissões negadas por padrão (v0.6.0)
- [x] Backlog P0/P1: proteção contra replay, auditoria de permissões,
  recuperação, isolamento, updates seguros, modelo de ameaças (na
  `main`, próxima versão)
- [ ] Backlog P2/P3: autonomia/planejamento, desempenho, custo, UX
- [ ] Notificações de build que falhou
- [ ] Companion no PC: rodar comandos permitidos no seu computador sob
  permissões do desktop (o Android continua sendo controle/aprovação)
- [ ] Plugins da comunidade (Jira, Vercel, Sentry…)

## Licença

[MIT](LICENSE)

*O Jarvinho é um projeto da comunidade e não é afiliado à Marvel nem a nenhum estúdio de cinema.*

<p align="center"><sub>Criado por A.Catropa</sub></p>
