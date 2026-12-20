# Jarvinho: plano do projeto

**Em uma frase:** um assistente de voz open source para o celular, feito para programadores. Ele conversa com a IA que você escolher e avisa o que está acontecendo nos seus projetos.

## Por que existe

Os assistentes de IA de celular são genéricos. Quem programa quer saber, longe do computador, se o build quebrou, se chegou um PR ou o que um erro significa. Também quer pedir isso por voz.

## Princípios

1. **Sem servidor próprio.** O app fala direto com a IA escolhida pelo usuário, então o projeto não tem custo de servidor.
2. **Traga sua IA.** O usuário escolhe entre:
   - a chave de API dele, da Anthropic (Claude) ou da OpenAI;
   - um modelo local no PC dele, pelo Ollama, na mesma rede Wi-Fi.
3. **Privacidade.** As chaves ficam só no aparelho, guardadas com `flutter_secure_storage`.
4. **Fácil de contribuir.** O código é pequeno e organizado, e as tarefas iniciais ficam marcadas como `good first issue`.

## Versão 0.1 (MVP)

| # | Função | Como |
|---|---|---|
| 1 | Chat por texto | Tela de conversa com a IA escolhida |
| 2 | Falar e ouvir | `speech_to_text` (microfone) e `flutter_tts` (voz do próprio celular, de graça) |
| 3 | Escolher a IA | Tela de configurações: provedor, modelo e chave ou endereço do Ollama |
| 4 | Painel do GitHub | Com um token de leitura, lista PRs abertos e o status do último build (GitHub Actions) dos repositórios escolhidos. A IA resume tudo em uma frase. |

Fica **fora** da 0.1: rodar comandos no PC, notificações em segundo plano, iPhone. Isso entra depois.

## Estrutura do código

```
lib/
  main.dart
  core/
    llm/            # um "provedor" por IA, todos com a mesma interface
      llm_provider.dart
      anthropic_provider.dart
      openai_provider.dart
      ollama_provider.dart
    voice/          # microfone e fala
    storage/        # configurações e chaves (seguro)
  features/
    chat/
    github/
    settings/
test/
```

Adicionar uma IA nova é criar um arquivo em `core/llm/`. Essa é a contribuição de entrada mais fácil para quem chega.

## Próximos passos (roadmap)

- 0.2: notificações quando um build falhar
- 0.3: "modo PC": um script pequeno no computador que deixa o Jarvinho rodar comandos permitidos (testes, logs)
- 0.4: iPhone
- Depois: plugins da comunidade (Jira, Vercel, Sentry...)

## Nome e identidade

"Jarvinho" é um apelido brincalhão. Para evitar problema com a marca da Marvel:
- não usar logo, cores, imagens, frases ou referências ao Homem de Ferro;
- identidade visual própria.
