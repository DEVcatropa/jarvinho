# Jarvinho: pesquisa de mercado

*Pesquisa feita em 20 de dezembro de 2026, com buscas na web. Cada afirmação tem um link para a fonte. Algumas fontes são blogs ou textos de empresas, e isso está indicado quando importa.*

## Resumo em 30 segundos

- Quase todo programador já usa IA, mas confia pouco nela e reclama de preço e de limites pouco claros.
- No celular, as opções são de dois tipos. Ou o app é de uma empresa só (GitHub, OpenAI), ou é um chat genérico que não sabe nada dos seus projetos.
- Nenhum projeto open source junta, no celular, quatro coisas: **voz**, **IA à sua escolha (inclusive local)**, **status dos projetos (PRs e builds)** e **nenhum servidor no meio**. Esse é o espaço do Jarvinho.

---

## 1. Lacunas e reclamações (com fontes)

| # | Lacuna ou reclamação | O que isso significa para o Jarvinho | Fonte |
|---|---|---|---|
| 1 | **A IA erra "por pouco".** A maior frustração dos programadores é receber respostas de IA "quase certas", e mais gente desconfia da precisão da IA do que confia nela. | O Jarvinho deve mostrar de onde tirou a resposta (o PR, o log do build) para a pessoa poder conferir. | [Stack Overflow Developer Survey 2025 (blog oficial)](https://stackoverflow.blog/2025/07/29/developers-remain-willing-but-reluctant-to-use-ai-the-2025-developer-survey-results-are-here/), [InfoWorld](https://www.infoworld.com/article/4031673/) |
| 2 | **Medo de agentes de IA.** A maioria se preocupa com a precisão dos agentes e com segurança e privacidade dos dados. | Começar "somente leitura" é uma vantagem, não uma limitação. | [ITPro sobre a pesquisa do Stack Overflow](https://www.itpro.com/software/development/developers-arent-quite-ready-to-place-their-trust-in-ai-nearly-half-say-they-dont-trust-the-accuracy-of-outputs-and-end-up-wasting-time-debugging-code) |
| 3 | **Preço e limites confusos.** O GitHub Copilot passou a cobrar "premium requests" em 2025, e o Cursor trocou o plano por limites dinâmicos. Usuários reclamam de não saber quanto gastam nem quando o limite volta. | "Traga sua chave" deixa o custo nas mãos do usuário, sem intermediário. Mostrar quantos tokens cada resposta usou ajuda ainda mais. | [The Register (Copilot)](https://www.theregister.com/2025/06/20/github_begins_enforcing_premium_request/), [Fórum do Cursor](https://forum.cursor.com/t/pro-plan-rate-limit-transparency-issues-need-specific-usage-details/113028?page=4), [HackerNoon](https://hackernoon.com/cursors-credit-based-plans-leave-developers-puzzled-frustrated) |
| 4 | **Ninguém usa uma IA só.** Em uma pesquisa com empresas, só 8% usam um único provedor de modelos, e 25% usam cinco ou mais. | Trocar de IA tem que ser fácil, e "adicionar um provedor" é a porta de entrada para contribuir. | [Stack Overflow blog, out. 2026](https://stackoverflow.blog/2026/10/21/survey-says-you-ll-swap-the-model-but-everything-you-build-around-it-is-staying-put/) |
| 5 | **Apps de celular vazam chaves de IA.** Estudos acharam chaves de API (inclusive de OpenAI e Gemini) embutidas no código de apps Android e iOS, onde qualquer um consegue extrair. | O Jarvinho nunca embute chave: cada pessoa cola a sua, e ela fica no armazenamento seguro do aparelho. Vale dizer isso no README. | [SecurityWeek (chaves Gemini em apps Android)](https://securityweek.com/google-api-keys-in-android-apps-expose-gemini-endpoints-to-unauthorized-access), [The Hacker News (282 apps iOS)](https://thehackernews.com/2026/06/282-ios-apps-found-leaking-llm-api-keys.html), [SC World](https://www.scworld.com/brief/android-ai-apps-expose-millions-of-files-due-to-hardcoded-secrets) |
| 6 | **O app oficial do GitHub deixa buracos.** Usuários pedem para disparar workflows pelo celular e reclamam que falta o resumo do build. | O painel do Jarvinho pode resumir o build em linguagem simples, algo que o app oficial não faz. | [Discussão na comunidade do GitHub](https://github.com/orgs/community/discussions/54943) |
| 7 | **Excesso de notificações.** Pesquisas sobre CI relatam "fadiga de notificações", e há programadores que ignoram os e-mails do GitHub porque parecem iguais a dezenas de outros sem importância. | Um resumo falado, curto e só com o que importa ("o build do main quebrou") resolve melhor do que mais uma notificação. | [Artigo acadêmico sobre falhas de build (arXiv)](https://arxiv.org/html/2504.11839v1), [DEV: centenas de notificações não lidas](https://dev.to/acolytex1ken_/i-had-hundreds-of-unread-github-notifications-so-i-built-this-55a6) |
| 8 | **O difícil é entender por que o build quebrou.** Quando investigar uma falha de CI é chato, as equipes só clicam em "rodar de novo" e seguem em frente. | Ler o log da falha e explicar a causa provável é o recurso mais útil que a IA pode dar no celular (ver "Mudanças sugeridas"). | [DEV: o gargalo é depurar depois da falha](https://dev.to/code-board/ci-failures-arent-the-bottleneck-the-debugging-after-them-is-m3k), [Estudo sobre reruns e falhas silenciosas (arXiv)](https://arxiv.org/html/2509.14347v1) |
| 9 | **Programar por voz é difícil de começar.** Quem tem lesão por esforço repetitivo (LER) depende de voz, mas relata curva de aprendizado alta, erros de reconhecimento e ferramentas caras (algumas custam US$ 300). | O Jarvinho não tenta "ditar código". Ele responde perguntas por voz, usando a voz do próprio celular, de graça. Isso é mais simples e acessível. | [Nature: programar com a voz](https://www.nature.com/articles/d41586-018-05588-x), [Estudo com desenvolvedores com deficiência (BCU)](https://www.open-access.bcu.ac.uk/15942/1/Creed_Voice_Coding_Experiences_Disabled_Developers%20%28Author%20Accepted%20Manuscript%29.pdf) |
| 10 | **Conectar o celular ao Ollama do PC exige configuração.** O Ollama precisa ser configurado para escutar na rede (por exemplo, `OLLAMA_HOST=0.0.0.0`), senão o celular não acha o servidor. | Uma tela de ajuda com esse passo e um botão "testar conexão" evitam a maioria das issues de "não funciona". | [DEV: usar Ollama pelo Android](https://dev.to/alichherawalla/how-to-use-ollama-from-your-android-phone-in-2026-auto-discovery-zero-setup-35li) |
| 11 | **Os assistentes de código no celular são de uma empresa só.** O Codex roda dentro do app do ChatGPT, e o GitHub Mobile usa o Copilot. Cada um prende você ao seu fornecedor. | O Jarvinho é o "lado neutro": a mesma tela para Claude, OpenAI ou um modelo local. | [YourStory (Codex no app do ChatGPT)](https://yourstory.com/ai-story/openai-coders-approve-ai-work-from-anywhere), [Changelog do GitHub Mobile](https://github.blog/changelog/2026-07-23-github-mobile-fix-failing-actions-checks-with-copilot-cloud-agent) |
| 12 | **Aprovar coisas no celular é arriscado.** Quem usa agentes pelo celular alerta que, na tela pequena, é fácil aprovar uma mudança sem ler direito. | Na v0.1 o Jarvinho só lê e explica, nunca aprova nem faz merge. Isso deve ser dito como promessa de segurança. | [Flavio Copes: agentes de código pelo celular](https://flaviocopes.com/coding-agents-from-phone/), [Coding with Roby](https://codingwithroby.substack.com/p/mobile-first-ai-coding-is-real) |

---

## 2. Projetos parecidos

| Projeto | O que faz | O que falta para o caso do Jarvinho | Fonte |
|---|---|---|---|
| **OpenJarvis** (Stanford) | Assistente pessoal que roda no seu computador, com modelos locais (Ollama e outros) ou na nuvem. Tem um modelo pronto de "assistente de código". Licença Apache 2.0. | Roda no computador (macOS, Linux ou WSL2), não é um app de celular e não tem foco em PRs e builds. | [Site do OpenJarvis](https://openjarvis.stanford.edu/), [Docs do LiteLLM](https://docs.litellm.ai/docs/projects/openjarvis.md) |
| **Continue** | Assistente de código open source dentro do VS Code e do JetBrains, com qualquer modelo, inclusive local. | Vive dentro do editor no PC. Não existe no celular e não tem voz. | [Docs do Continue](https://docs.continue.dev), [GitHub do Continue](https://github.com/continuedev/continue) |
| **Open Interpreter 01** | App de voz (Android e iOS) que controla o seu computador por meio de um servidor instalado nele. Licença AGPL-3.0. | Exige servidor no PC e é um assistente geral. Não acompanha PRs nem builds. | [GitHub do 01](https://github.com/openinterpreter/01), [App 01 no GitHub](https://github.com/openinterpreter/01-app) |
| **GitTouch** | Cliente open source de GitHub, GitLab, Gitea e outros, feito em Flutter. | Não tem IA nem voz, e o AlternativeTo o marca como descontinuado. | [GitHub do GitTouch](https://github.com/pd4d10/git-touch), [AlternativeTo](https://alternativeto.net/software/gittouch/about) |
| **GitHub Mobile** (oficial) | Mostra PRs e Actions, permite rodar workflows de novo e já conserta checks com o Copilot. | Fechado, usa só o Copilot e não tem conversa por voz. | [Blog do GitHub: Actions no Mobile](https://github.blog/news-insights/product-news/bringing-github-actions-to-github-mobile/), [Changelog 2026](https://github.blog/changelog/2026-07-23-github-mobile-fix-failing-actions-checks-with-copilot-cloud-agent) |
| **Clientes de Ollama para Android** (Ollama App em Flutter, Maid) | Chat com o Ollama do seu PC ou com servidores compatíveis com OpenAI. | Só chat. Não sabem nada dos seus projetos e não têm voz como foco. | [Ollama App (Flutter)](https://github.com/SMuflhi/ollama-app-for-Android-), [Maid no F-Droid](https://f-droid.org/packages/com.hatsyrei.maidnative/) |
| **Apps de "agente no celular"** (Pseudocoder, CodeAgent Mobile) | Conectam o celular a um agente que roda no seu PC, para revisar diffs e aprovar comandos. | Precisam de um agente rodando no PC, e as fontes não mostram código aberto. | [Pseudocoder na App Store](https://apps.apple.com/us/app/pseudocoder/id6757658447), [CodeAgent Mobile](https://www.indiehackers.com/product/codeagent-mobile) |

**O que nenhum deles faz no celular:** juntar voz, IA à escolha do usuário (inclusive local), status do GitHub resumido pela IA e nenhum servidor próprio, tudo em código aberto.

---

## 3. Onde o Jarvinho deve ser diferente (em ordem de prioridade)

1. **"Como estão meus projetos?" por voz.** Um resumo falado de PRs e builds em uma frase, sem abrir nada. Nenhum projeto parecido faz isso (seções 1 e 2, lacunas 6, 7 e 11).
2. **"Por que o build quebrou?"** A IA lê o log da falha e explica a causa provável em linguagem simples. É o problema que dói de verdade (lacuna 8) e mostra a fonte da resposta, o que ajuda na confiança (lacuna 1).
3. **Sua IA, sua chave, nenhum servidor.** Claude, OpenAI ou um modelo local, sem conta, sem assinatura e sem chave embutida no app (lacunas 3, 4 e 5).
4. **Seguro por padrão.** Somente leitura na v0.1: o app explica, mas não aprova nem faz merge (lacunas 2 e 12).
5. **Feito para contribuir.** Cada IA nova é um arquivo só, e as tarefas iniciais vêm prontas. Isso vira comunidade e espalha o projeto (seção 6).

---

## 4. Pitch de uma linha (em inglês)

> **"Ask your phone 'did my build pass?': an open-source voice assistant for developers that runs on the AI you choose, with no backend."**

---

## 5. Plano de lançamento para viralizar

### O que mostra que funciona

- Repositórios que começam com uma **demo em GIF** costumam ir melhor do que os que começam com código. Um GIF curto, de 20 a 30 segundos, no topo do README é o formato mais citado. ([daily.dev](https://daily.dev/blog/promote-open-source-project-step-by-step-launch-guide/), [DEV: 500 estrelas em 24h](https://dev.to/bobsingor/how-i-got-500-stars-in-24-hours-on-my-first-public-github-repo-1afg))
- No Hacker News, quem clica olha por uns 10 segundos e vai embora. Não vai criar conta nem baixar nada, então uma demo sem cadastro ajuda muito. ([DEV: checklist de Show HN](https://dev.to/maxxmini/how-i-prepared-my-show-hn-launch-a-solo-dev-checklist-3fh0))
- O efeito do HN em estrelas acaba rápido: 92% acontece nas primeiras 48 horas. A análise de 188 mil posts aponta **segunda-feira 00:00 UTC** (domingo, 21h em Brasília) como o melhor horário. ([Show HN by the Numbers](https://danfking.github.io/blog/2026/04/23/show-hn-by-the-numbers/))
- Outra pesquisa diz que o horário pesa, mas que a etiqueta "Show HN" sozinha não dá vantagem. Ou seja, o post precisa ser bom. ([arXiv: Launch-Day Diffusion](https://arxiv.org/html/2511.04453v1))
- Título honesto e sem exagero, nada de pedir votos, e ficar no post respondendo comentários. ([Lucas Costa](https://www.lucasfcosta.com/hn-launch), [Guia de HN](https://mentionme.appspot.com/blog/hacker-news-marketing/))
- Mostrar o projeto antes em comunidades menores (como r/selfhosted) ajudou outro autor a chegar à primeira página do HN. ([daily.dev](https://daily.dev/blog/promote-open-source-project-step-by-step-launch-guide/))
- Tratar o lançamento como uma série de posts: arquitetura, comparação, lições aprendidas. ([daily.dev](https://daily.dev/blog/promote-open-source-project-proven-channels/))
- No Product Hunt, projetos open source de dev já ganharam "produto do dia" se posicionando como alternativa aberta a algo conhecido. ([DEV: produtos dev no Product Hunt 2025](https://dev.to/fmerian/5-awesome-dev-first-products-launched-on-product-hunt-in-2025-29i8))

### A demo para gravar (30 segundos, vertical, com som)

1. **0–3 s:** celular na mão, longe do computador. Texto na tela: *"Away from my laptop."*
2. **3–12 s:** a pessoa fala: *"How are my projects?"* O Jarvinho responde em voz alta: *"Two open PRs. The main build failed in the login tests."*
3. **12–22 s:** a pessoa pergunta: *"Why did it fail?"* O Jarvinho explica a causa a partir do log e mostra o trecho na tela.
4. **22–28 s:** nas configurações, troca de Claude para um modelo local no Ollama, e a mesma pergunta funciona.
5. **28–30 s:** texto final: *"Open source. Your AI. No backend."* e o link do GitHub.

Grave em inglês (alcance mundial) e faça uma versão em português para as redes do Brasil. Sem nenhuma referência ao Homem de Ferro, como manda o `PLANO.md`.

### Ordem dos posts

| Quando | Onde | O quê |
|---|---|---|
| Antes de tudo | GitHub | README com o GIF no topo, APK pronto em *Releases*, modo demo, pelo menos 10 issues `good first issue` abertas |
| Semana −2 | r/FlutterDev, dev.to | Post "como fiz", mostrando o código e a arquitetura de provedores. Juntar as primeiras estrelas e o primeiro feedback |
| Semana −1 | r/selfhosted, r/LocalLLaMA | O ângulo "funciona com o seu Ollama, sem nuvem e sem conta" |
| Dia D (domingo, 21h em Brasília) | **Show HN** | Título sugerido: *"Show HN: Jarvinho – open-source voice assistant for developers on Android"*. Ficar 3 a 4 horas respondendo comentários |
| Dia D+1 e D+2 | X/Twitter, LinkedIn, Bluesky, comunidades brasileiras de dev | O vídeo de 30 s, nativo em cada rede (não só o link) |
| Dia D+7 | Product Hunt | Lançamento na categoria open source, já com os números e depoimentos do HN |
| Semanas seguintes | dev.to, blog | Série: "por que sem backend", "comparação com X", "lições do lançamento" |

---

## 6. Tarefas sugeridas para `good first issue`

Estudos mostram que essas issues ajudam quem está chegando a dar o primeiro passo ([TU Delft](https://repository.tudelft.nl/record/uuid:c5ad4296-6ab7-4a3a-8e4b-73216cf38012)). Mas muitas acabam não sendo resolvidas por novatos ([arXiv, 2026](https://arxiv.org/abs/2604.27532)), então cada uma deve ser pequena, ter passos claros e indicar qual arquivo mexer.

1. **Novo provedor de IA:** Gemini, Mistral, Groq ou OpenRouter, cada um uma issue (um arquivo em `lib/core/llm/`).
2. **Nova tradução:** espanhol, francês, alemão, hindi etc., cada idioma uma issue.
3. **Testes** para a leitura da resposta de cada provedor (`test/`).
4. **Botão "copiar resposta"** no chat.
5. **Ajuste de velocidade e de voz** do TTS nas configurações.
6. **Rótulos de acessibilidade** (leitor de tela) nos botões do chat e do painel.
7. **Botão "testar conexão"** na configuração do Ollama.
8. **Tela vazia amigável** no painel do GitHub ("nenhum repositório escolhido ainda").
9. **Tema escuro**, se ainda não existir.
10. **Capturas de tela e GIF** atualizados no README.

---

## Mudanças sugeridas para a v0.1

*Sugestões apenas. O `PLANO.md` não foi alterado.*

1. **Adicionar "Por que o build falhou?"** (lacuna 8). Quando o último build falhar, o app baixa o log do job que falhou pela API do GitHub Actions e pede à IA um resumo da causa provável. Continua somente leitura, mas o token de leitura precisa da permissão de ler Actions.
2. **Provedor "compatível com OpenAI", com endereço configurável** (lacuna 4). Sai quase de graça a partir do `openai_provider.dart` e já cobre OpenRouter, LM Studio, Groq e outros. É o que os clientes parecidos oferecem ([Maid](https://f-droid.org/packages/com.hatsyrei.maidnative/), [Cumbersome](https://apps.apple.com/us/app/id6753016821)).
3. **Ajuda do Ollama com botão "testar conexão"** (lacuna 10). A tela explica o `OLLAMA_HOST=0.0.0.0` e mostra um erro claro quando não conecta.
4. **Modo demo sem chave**, com projetos e respostas de exemplo, para quem chega pelo Hacker News testar em 10 segundos ([DEV: checklist de Show HN](https://dev.to/maxxmini/how-i-prepared-my-show-hn-launch-a-solo-dev-checklist-3fh0)).
5. **Frase de segurança no README e no app:** "somente leitura, chaves só no seu aparelho, nenhum servidor" (lacunas 2, 5 e 12).
