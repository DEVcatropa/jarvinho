import 'package:flutter_test/flutter_test.dart';
import 'package:jarvinho/core/voice/voice_commands.dart';

void main() {
  VoiceIntent? intentOf(String phrase) => parseVoiceCommand(phrase)?.intent;

  group('Portuguese commands', () {
    test('explain error', () {
      expect(intentOf('explica esse erro'), VoiceIntent.explainError);
      expect(intentOf('Me explica o erro, por favor.'), VoiceIntent.explainError);
      expect(intentOf('explique este erro para mim'), VoiceIntent.explainError);
    });

    test('summarize pull request, with and without a number', () {
      expect(parseVoiceCommand('resume os PRs'), const VoiceCommand(VoiceIntent.summarizePullRequest));
      expect(
        parseVoiceCommand('Resume o PR 28!'),
        const VoiceCommand(VoiceIntent.summarizePullRequest, pullRequestNumber: 28),
      );
      expect(parseVoiceCommand('resume o pull request número 7')?.pullRequestNumber, 7);
      expect(parseVoiceCommand('faz um resumo do PR #30')?.pullRequestNumber, 30);
    });

    test('compare models, prompt library, use prompt', () {
      expect(intentOf('compara os modelos'), VoiceIntent.compareModels);
      expect(intentOf('abre a biblioteca de prompts'), VoiceIntent.openPromptLibrary);
      expect(intentOf('mostra a biblioteca de prompts'), VoiceIntent.openPromptLibrary);
      expect(
        parseVoiceCommand('usa o prompt revisão de código'),
        const VoiceCommand(VoiceIntent.usePrompt, promptName: 'revisao de codigo'),
      );
      expect(parseVoiceCommand('usa o prompt de testes')?.promptName, 'testes');
    });

    test('camera and robot team', () {
      expect(intentOf('abre a câmera'), VoiceIntent.openCamera);
      expect(intentOf('fotografa o código'), VoiceIntent.openCamera);
      expect(intentOf('tira uma foto do código'), VoiceIntent.openCamera);
      expect(intentOf('escaneia o código'), VoiceIntent.openCamera);
      expect(intentOf('abre a equipe de robôs'), VoiceIntent.openOrchestrator);
      expect(intentOf('abre o orquestrador'), VoiceIntent.openOrchestrator);
      expect(intentOf('mostra a equipe de robôs'), VoiceIntent.openOrchestrator);
    });

    test('defense lab', () {
      expect(intentOf('abre o laboratório'), VoiceIntent.openDefenseLab);
      expect(intentOf('abre o laboratório de defesa'), VoiceIntent.openDefenseLab);
      expect(intentOf('abre o lab'), VoiceIntent.openDefenseLab);
      expect(intentOf('open lab'), VoiceIntent.openDefenseLab);
      expect(intentOf('open the defense lab'), VoiceIntent.openDefenseLab);
      expect(parseVoiceCommand('abre o laboratório da escola amanhã'), isNull);
    });

    test('guide and plain code', () {
      expect(intentOf('abre o guia'), VoiceIntent.openGuide);
      expect(intentOf('abre a ajuda'), VoiceIntent.openGuide);
      expect(intentOf('open guide'), VoiceIntent.openGuide);
      expect(intentOf('open the help'), VoiceIntent.openGuide);
      expect(intentOf('abre o menu'), VoiceIntent.openMenu);
      expect(intentOf('open menu'), VoiceIntent.openMenu);
      expect(intentOf('quero configurar uma ia'), VoiceIntent.setupAi);
      expect(intentOf('conecta o Firecrawl'), VoiceIntent.openFirecrawl);
      expect(intentOf('abre o firecrawl'), VoiceIntent.openFirecrawl);
      expect(intentOf('connect firecrawl'), VoiceIntent.openFirecrawl);
      expect(intentOf('explica esse código'), VoiceIntent.explainCode);
      expect(intentOf('explain this code'), VoiceIntent.explainCode);
      expect(intentOf('explain the code in plain words'), VoiceIntent.explainCode);
      expect(parseVoiceCommand('explica esse código do banco para mim amanhã'), isNull);
    });

    test('builds and interview', () {
      expect(intentOf('verifica os builds'), VoiceIntent.checkBuilds);
      expect(intentOf('como estão os builds?'), VoiceIntent.checkBuilds);
      expect(intentOf('mostra o status dos builds'), VoiceIntent.checkBuilds);
      expect(intentOf('inicia a entrevista'), VoiceIntent.startInterview);
      expect(intentOf('começa uma entrevista'), VoiceIntent.startInterview);
    });

    test('navigation', () {
      expect(intentOf('abre as configurações'), VoiceIntent.openSettings);
      expect(intentOf('vai para os ajustes'), VoiceIntent.openSettings);
      expect(intentOf('abre o GitHub'), VoiceIntent.openGithub);
      expect(intentOf('volta para o chat'), VoiceIntent.openChat);
      expect(intentOf('abre a conversa'), VoiceIntent.openChat);
    });

    test('chat actions', () {
      expect(intentOf('apaga o histórico'), VoiceIntent.clearHistory);
      expect(intentOf('limpa o histórico da conversa'), VoiceIntent.clearHistory);
      expect(intentOf('regenera a resposta'), VoiceIntent.regenerate);
      expect(intentOf('gera outra resposta'), VoiceIntent.regenerate);
      expect(intentOf('responde de novo'), VoiceIntent.regenerate);
      expect(intentOf('para de falar'), VoiceIntent.stopSpeaking);
      expect(intentOf('para a voz'), VoiceIntent.stopSpeaking);
    });

    test('wake word and politeness are optional', () {
      expect(intentOf('Jarvinho, abre as configurações'), VoiceIntent.openSettings);
      expect(intentOf('por favor, para de falar'), VoiceIntent.stopSpeaking);
      expect(intentOf('pode verificar os builds'), VoiceIntent.checkBuilds);
    });
  });

  group('English commands', () {
    test('every intent', () {
      expect(intentOf('explain this error'), VoiceIntent.explainError);
      expect(intentOf('explain the error to me'), VoiceIntent.explainError);
      expect(
        parseVoiceCommand('summarize the pull requests'),
        const VoiceCommand(VoiceIntent.summarizePullRequest),
      );
      expect(parseVoiceCommand('summarize PR number 12')?.pullRequestNumber, 12);
      expect(intentOf('compare the models'), VoiceIntent.compareModels);
      expect(intentOf('open the prompt library'), VoiceIntent.openPromptLibrary);
      expect(
        parseVoiceCommand('use the prompt code review'),
        const VoiceCommand(VoiceIntent.usePrompt, promptName: 'code review'),
      );
      expect(intentOf('check the builds'), VoiceIntent.checkBuilds);
      expect(intentOf('how are the builds'), VoiceIntent.checkBuilds);
      expect(intentOf('show build status'), VoiceIntent.checkBuilds);
      expect(intentOf('start an interview'), VoiceIntent.startInterview);
      expect(intentOf('open settings'), VoiceIntent.openSettings);
      expect(intentOf('go to GitHub'), VoiceIntent.openGithub);
      expect(intentOf('go back to chat'), VoiceIntent.openChat);
      expect(intentOf('clear the history'), VoiceIntent.clearHistory);
      expect(intentOf('regenerate the answer'), VoiceIntent.regenerate);
      expect(intentOf('generate another answer'), VoiceIntent.regenerate);
      expect(intentOf('open the camera'), VoiceIntent.openCamera);
      expect(intentOf('scan the code'), VoiceIntent.openCamera);
      expect(intentOf('photograph the code'), VoiceIntent.openCamera);
      expect(intentOf('open the robot team'), VoiceIntent.openOrchestrator);
      expect(intentOf('open the orchestrator'), VoiceIntent.openOrchestrator);
      expect(intentOf('open the defense lab'), VoiceIntent.openDefenseLab);
      expect(intentOf('stop speaking'), VoiceIntent.stopSpeaking);
      expect(intentOf('please stop talking'), VoiceIntent.stopSpeaking);
    });
  });

  group('ambiguous dictation stays a message', () {
    test('command words inside a longer sentence', () {
      for (final phrase in [
        'explica esse erro de compilação do projeto',
        'resume o PR 28 e me diz se posso aprovar',
        'o que você acha de comparar os modelos novos?',
        'quero abrir as configurações do roteador',
        'como faço para apagar o histórico do navegador?',
        'ele pediu para parar de falar na reunião',
        'explain this error in the build output from yesterday',
        'summarize the pull request discussion we had',
        'open settings in the other app and check the builds',
        'the interview starts tomorrow at nine',
        'abre a câmera do celular para tirar uma foto da família',
        'open the camera app on my phone',
        'a equipe de robôs da fábrica parou',
      ]) {
        expect(parseVoiceCommand(phrase), isNull, reason: phrase);
      }
    });

    test('a purpose clause after prompt is not a prompt name', () {
      expect(parseVoiceCommand('usa o prompt para resumir esse texto'), isNull);
      expect(parseVoiceCommand('use the prompt to write a test'), isNull);
    });

    test('ordinary questions and empty input', () {
      expect(parseVoiceCommand('qual é a capital da França?'), isNull);
      expect(parseVoiceCommand(''), isNull);
      expect(parseVoiceCommand('   '), isNull);
      expect(parseVoiceCommand('Jarvinho'), isNull);
    });
  });
}
