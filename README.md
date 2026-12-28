# Figurinha Secreta

Jogo de adivinhar o boneco dos outros, de 2 a 5 celulares. Roda no navegador e também compila como app de Android e iOS.

## Regras

**Com 2 jogadores:** cada um pergunta na sua vez e abaixa as figurinhas à mão. Um chute decide: acertou, venceu; errou, o outro vence.

**Com 3 a 5 jogadores:**

- Cada um escolhe 1 entre 3 bonecos, e ninguém repete.
- Na sua vez, faça uma pergunta ou chute o boneco de quem quiser. Nas perguntas prontas o app abaixa as figurinhas sozinho.
- A pergunta vai para uma pessoa só, e todos veem a resposta. Na sua primeira vez é quem vem depois de você na fila; nas seguintes, a próxima pessoa, pulando quem já foi descoberto ou está fora da tela.
- Acertar o chute vale 1 ponto. Errar faz perder a próxima vez.
- Quem foi descoberto continua jogando. O último boneco escondido ganha 2 pontos.
- Vence quem tiver mais pontos; no empate, quem ficou escondido por mais tempo.
- Tempo: 45 s para escolher o boneco, 60 s por vez e 15 s para responder. Quando acaba, o app decide ou passa a vez.
- Quem sai da tela por uns 30 s só perde a vez e pode voltar. Depois de 3 minutos fora, a rodada pode acabar sem a pessoa.

## Testar neste computador

```bash
flutter build web --release --no-web-resources-cdn --pwa-strategy=none
```

```bash
dart tool/servidor_local.dart
```

Abra `http://localhost:4000` numa aba e `http://127.0.0.1:4000` em outra: cada uma vale por um celular. Para mais jogadores, use `http://a.localhost:4000`, `http://b.localhost:4000` e assim por diante.

Para testar sozinho com mais gente, crie uma sala e chame jogadores automáticos, trocando `ABCDE` pelo código dela:

```bash
flutter test test/manual/jogadores_automaticos_test.dart --dart-define=SALA=ABCDE --dart-define=QUANTOS=4
```

Para conferir a conexão com o Supabase, os jogadores automáticos criam uma sala e disputam uma rodada sozinhos:

```bash
flutter test test/manual/jogadores_automaticos_test.dart --dart-define-from-file=config/supabase.json --dart-define=CRIAR=true --dart-define=QUANTOS=5
```

## Publicar

1. Copie `config/supabase.exemplo.json` para `config/supabase.json` e preencha com o endereço e a chave publishable do projeto. O jogo só usa o Realtime (Broadcast em canal público), sem tabelas.
2. Compile e envie para o GitHub Pages:

```bash
sh tool/publicar.sh
```

No plano grátis, o Supabase pausa o projeto depois de uma semana sem uso. Se o jogo parar de conectar, reative o projeto no painel.

## Onde mexer

- `lib/game/personagens.dart`: os 40 bonecos e seus traços.
- `lib/game/perguntas.dart`: as perguntas prontas.
- `lib/art/boneco.dart`: o desenho. `flutter test test/folha_de_bonecos_test.dart` gera imagens de todos em `build/folhas`.
- `lib/ui/salto.dart`: a animação de vitória.
- `lib/game/juiz.dart`: as regras, os pontos e os limites de tempo.
- `lib/game/partida.dart` e `lib/game/jogo.dart`: o estado da partida e a sincronia entre os celulares. Um celular organiza a partida; se ele sair ou sumir, outro assume (só com 3 ou mais).
