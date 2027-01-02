## Caminho do hacker ético: comece por aqui
Hacker ético (hacker branco, white hat, pentester) procura falhas com permissão e ajuda a corrigir. A regra que separa a profissão do crime é a autorização: só teste o que é seu ou o que o dono autorizou por escrito, com alvo, datas e limites definidos. No Brasil, invadir dispositivo alheio é crime (Código Penal, art. 154-A).
Passo 1, base: redes (IP, portas, DNS, HTTP), Linux e terminal, uma linguagem (Python é boa para começar) e como um site funciona.
Passo 2, laboratório: monte um ambiente controlado no seu computador, com máquinas virtuais em rede isolada da internet. Use alvos feitos para treinar, como OWASP Juice Shop, OWASP WebGoat e DVWA. Nunca treine em sites reais.
Passo 3, falhas mais comuns: estude o OWASP Top 10 uma por uma. Para cada falha, entenda, reproduza no laboratório, corrija e teste de novo.
Passo 4, método: siga o OWASP Web Security Testing Guide para sites e o NIST SP 800-115 para o processo inteiro.
Passo 5, relatório: descreva a falha, o impacto, como repetir o teste e como corrigir. É o relatório que o cliente paga.
Passo 6, prática legal: competições CTF e programas de bug bounty, sempre dentro das regras publicadas de cada programa.
## Teste de segurança em ambiente controlado: achar os pontos fracos e se defender
Use só em sistema seu ou com autorização por escrito, de preferência numa cópia de teste e com backup feito.
1. Defina o alvo e o limite: quais endereços, contas e horários entram, e quem avisar se algo cair.
2. Faça a lista do que existe: sites, servidores, portas abertas, programas e versões, contas e integrações. O que ninguém lembra que existe costuma ser o ponto mais fraco.
3. Verifique o básico primeiro: atualizações atrasadas, senhas padrão, login sem segundo fator, painéis abertos para a internet, backup nunca testado, chaves escritas no código.
4. Verifique cada entrada de dados: login, busca, formulários, envio de arquivo e API, seguindo o OWASP Web Security Testing Guide.
5. Dê uma nota para cada falha: qual a chance de ser usada e qual o estrago. Corrija primeiro o que é fácil de explorar e causa muito dano.
6. Para cada falha, escreva a defesa, aplique e repita o mesmo teste para provar que fechou.
7. Pare e avise o dono se encontrar dados pessoais ou sinais de invasão real.
Para uma análise com o Jarvinho, descreva o sistema, sem senhas nem chaves: que programas usa, o que está aberto para a internet, quem entra e como. Ele aponta os prováveis pontos fracos e a defesa. Ele não varre a rede sozinho.
