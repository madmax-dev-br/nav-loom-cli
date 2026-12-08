---
name: navloom-record-user
description: Gravar o que uma pessoa faz com as próprias mãos num app Android (aparelho via adb) com o CLI navloom - o app abre do zero, ela usa no ritmo normal e o navloom registra toques, toques longos e duplos, rolagens, arrastos, voltar, digitação e pinça pelo componente da árvore (nunca por pixel), montando um roteiro refazível. Use quando a pessoa quiser mostrar um caminho, demonstrar um fluxo ou pedir "me observa", "grava o que eu fizer".
---

# Gravar o que a pessoa faz (navloom watch)

A pessoa usa o aparelho; o navloom grava os toques do touchscreen (`getevent`) e captura a tela sem parar, tudo no relógio do aparelho. Quando ela termina, o roteiro é montado de uma vez a partir dessas duas gravações, então o ritmo dela não atrapalha.

Se `navloom` não existir no PATH: `<repo nav-loom-cli>/install.sh`. Só Android (o simulador do iOS não expõe os toques).

## Fluxo

1. Confirme aparelho e app (`navloom devices`; `navloom init --device <id> --app <pacote> --map <pasta>` se o mapa ainda não existe). Aparelho físico só com autorização da pessoa.
2. Comece (o app sempre abre do zero; `--keep` só se a pessoa pedir para continuar de onde está):
   ```sh
   navloom watch start --name "trocar botijão"
   ```
3. Diga: "Pode usar o app, no seu ritmo normal. Me avise quando terminar." Não faça nada no aparelho enquanto isso. `navloom watch status` conta gestos e capturas se ela perguntar se está gravando.
4. Quando ela disser que terminou:
   ```sh
   navloom watch stop
   ```
   A saída lista cada passo (`[5] painel tap HISTÓRICO -> historico`) e o caminho do roteiro.
5. Revise com a pessoa os passos marcados:
   - `(pelo mapa)`: ela tocou de novo antes de uma captura mostrar o resultado; o destino veio do grafo de navegação.
   - `(incerto)`: nem captura nem grafo confirmaram; ou o item de lista foi tocado depois de uma rolagem que nenhuma captura viu. Pergunte se o roteiro está certo (no Cursor, `AskQuestion`).
6. Nomeie e descreva as telas novas (`tela nova: x` na saída), como na skill navloom-record-agent: `navloom name`, `navloom note`.
7. Ofereça refazer sozinho: `navloom replay <id>` (skill navloom-replay).

## O que vira passo

- **toque, toque longo (≥ 0,6 s), toque duplo**: pelo componente sob o dedo na tela que a pessoa via (o de cima, quando há sobreposição; até 4% da largura de distância conta). Só sem componente vira `point` em fração da tela.
- **rolagem**: `start`/`end` em fração da tela, duração em ms e o contêiner rolado (`in`). Sem lista sob o dedo vira `drag`, com o componente agarrado em `target`.
- **gestos do sistema**: da borda para dentro = `back`; de baixo para cima = `home`; teclas físicas também.
- **teclado**: toques no teclado viram um passo `type` no campo tocado, com o texto lido do campo; senha vira `secret` (nome do campo), nunca o valor.
- **dois dedos**: `pinch` (ampliar/reduzir, centro, escala). O replay pula (o adb não faz dois dedos).
- **mudanças sozinhas** (carregamento, redirecionamento): `auto`.

## Se algo não aparecer

`<mapa>/.navloom/watch-<id>/` guarda tudo: `touch.raw` (linhas do touchscreen), `caps/` (capturas com horário), `gestures.tsv`, `debug.log` (cada gesto e a decisão tomada). Dá para remontar depois de ajustar algo: `navloom watch build <pasta>`.
