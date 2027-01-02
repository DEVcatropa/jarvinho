# AI providers in Jarvinho — yes, the AIs already work

**English** · [Português](#provedores-de-ia-no-jarvinho--sim-as-ias-já-funcionam)

Jarvinho already talks to real AIs. You do not need to build anything
or wait for a future version: pick an AI, paste your key once in the
guided setup, and start talking by text or voice.

## Which AIs work today

| Option | What it is | Key needed? |
| --- | --- | --- |
| **DeepSeek** (suggested first) | Low-cost AI, free credits on signup, through its official API | Yes, your DeepSeek key, pasted once |
| **Claude** (Anthropic) | Anthropic's AI, through its official API | Yes, your Anthropic key |
| **OpenAI** | OpenAI's AI, through its official API | Yes, your OpenAI key |
| **Google Gemini** | Google's AI, through its official API | Yes, your Gemini key |
| **Ollama (local)** | An AI model running on your own computer | No key — just your computer's address |
| **OpenAI-compatible server** | Services such as OpenRouter, LM Studio or Groq | Depends on the service |
| **Demo mode** | A built-in sample brain to look around the app | No key at all |

## Setting up is guided

You do not have to hunt through settings. Say or tap
**"I want to set up an AI"** and Jarvinho walks you through it in
plain language:

1. It checks whether a local Ollama model is reachable.
2. It offers demo mode instantly, so you can try the app in a minute.
3. DeepSeek is suggested first (low-cost, free signup credits at
   platform.deepseek.com/api_keys). For DeepSeek, Claude, OpenAI or
   Gemini, it opens the provider's key page,
   you paste the key **once**, Jarvinho tests it, saves it and
   selects the provider and model for you.

Honest limit: Jarvinho cannot create an account or a key for you —
that account is yours. Everything after pasting the key is automatic.

## No key? You can still use it

- **Demo mode** works with no key and no account, to explore the app.
- **Ollama** runs a model on your own computer: no key, no per-message
  cost, and your conversations stay on your own network.

## More than one AI at the same time

- **Compare models:** ask every configured AI the same question and
  see the answers side by side; copy or use the one you like.
- **Robot team:** a coordinator plans the task, a specialist AI
  executes it and a verifier checks the result. Jarvinho routes each
  step to the AI that does that kind of task best, learns from
  successes, and rotates/fails over between keys and providers when
  one is unavailable.

## Privacy: your keys stay on your device

- Jarvinho has **no server and no account** of its own.
- API keys are stored only on your device, in secure storage.
- Your messages go from your device straight to the AI provider you
  chose (or nowhere, with Ollama/demo).
- The code is open source, so anyone can check this.

---

# Provedores de IA no Jarvinho — sim, as IAs já funcionam

[English](#ai-providers-in-jarvinho--yes-the-ais-already-work) · **Português**

O Jarvinho já conversa com IAs de verdade. Você não precisa montar
nada nem esperar uma versão futura: escolha uma IA, cole sua chave uma
vez no assistente guiado e comece a conversar por texto ou voz.

## Quais IAs funcionam hoje

| Opção | O que é | Precisa de chave? |
| --- | --- | --- |
| **DeepSeek** (sugerido primeiro) | IA barata, créditos grátis ao criar a conta, pela API oficial | Sim, sua chave do DeepSeek, colada uma vez |
| **Claude** (Anthropic) | A IA da Anthropic, pela API oficial | Sim, sua chave da Anthropic |
| **OpenAI** | A IA da OpenAI, pela API oficial | Sim, sua chave da OpenAI |
| **Google Gemini** | A IA do Google, pela API oficial | Sim, sua chave do Gemini |
| **Ollama (local)** | Um modelo de IA rodando no seu próprio computador | Não — só o endereço do seu computador |
| **Servidor compatível com OpenAI** | Serviços como OpenRouter, LM Studio ou Groq | Depende do serviço |
| **Modo demo** | Um cérebro de exemplo embutido para conhecer o app | Não, nenhuma chave |

## A configuração é guiada

Você não precisa caçar nas configurações. Fale ou toque
**"quero configurar uma IA"** e o Jarvinho conduz tudo em linguagem
simples:

1. Ele verifica se há um modelo local do Ollama acessível.
2. Ele oferece o modo demo na hora, para testar o app em um minuto.
3. O DeepSeek é sugerido primeiro (barato, créditos grátis em
   platform.deepseek.com/api_keys). Para DeepSeek, Claude, OpenAI ou
   Gemini, ele abre a página de chaves do
   provedor, você cola a chave **uma vez**, o Jarvinho testa, salva e
   seleciona o provedor e o modelo por você.

Limite honesto: o Jarvinho não pode criar uma conta ou chave por
você — essa conta é sua. Depois de colar a chave, tudo é automático.

## Sem chave? Dá para usar mesmo assim

- **Modo demo** funciona sem chave e sem conta, para explorar o app.
- **Ollama** roda um modelo no seu próprio computador: sem chave, sem
  custo por mensagem, e suas conversas ficam na sua rede.

## Mais de uma IA ao mesmo tempo

- **Comparar modelos:** faça a mesma pergunta a todas as IAs
  configuradas e veja as respostas lado a lado; copie ou use a que
  preferir.
- **Equipe de robôs:** um coordenador planeja a tarefa, uma IA
  especialista executa e um verificador confere o resultado. O
  Jarvinho distribui cada etapa para a IA que vai melhor naquele tipo
  de tarefa, aprende com os acertos e rotaciona/alterna entre chaves
  e provedores quando um está indisponível.

## Privacidade: suas chaves ficam no seu aparelho

- O Jarvinho **não tem servidor nem conta** própria.
- As chaves de API ficam guardadas só no seu aparelho, em
  armazenamento seguro.
- Suas mensagens vão do seu aparelho direto para o provedor de IA que
  você escolheu (ou para lugar nenhum, com Ollama/demo).
- O código é aberto, então qualquer pessoa pode conferir isso.
