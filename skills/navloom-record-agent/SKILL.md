---
name: navloom-record-agent
description: Gravar a navegação que o próprio agente faz num app Android (aparelho ou emulador via adb) com o CLI navloom - observar a tela, tocar, digitar, rolar - gerando um roteiro refazível (passos pelo componente na árvore, nunca por pixel) e um arquivo por tela (YAML + Markdown com captura). Use quando pedirem para o agente percorrer, mapear, documentar ou gravar um fluxo de um app mobile, ou explorar telas para depois refazer.
---

# Gravar o que o agente faz (navloom)

O CLI `navloom` faz o trabalho repetitivo: cada ação toca, espera a tela assentar, reconhece a tela, grava o passo e imprime a tela nova. Você só decide o próximo toque.

Se `navloom` não existir no PATH: `<repo nav-loom-cli>/install.sh` (ou chame `<repo>/bin/navloom`). Requisitos: `adb`, `awk`, `jq` (o macOS já traz awk e jq).

## Fluxo

1. **Mapa e aparelho.** Pergunte onde gravar se não estiver claro (no Cursor, `AskQuestion`): pasta do repositório do app (versionável, ex. `docs/telas`) ou pasta de trabalho.
   ```sh
   navloom devices
   navloom init --device <id> --app <pacote> --map docs/telas     # ou export NAVLOOM_MAP=docs/telas
   ```
   Não toque num aparelho físico sem a pessoa dizer que pode. Vários aparelhos: pergunte qual.
2. **Comece a gravar** (abre o app do zero; `--keep` continua de onde está):
   ```sh
   navloom rec start --name "trocar botijão"
   ```
3. **Navegue.** Cada comando já mostra a tela resultante; não rode `observe` depois de agir.
   ```sh
   navloom tap "Medir agora"          # texto, eN, #resource-id; x,y só como último recurso
   navloom tap e7 --long              # toque longo (--double: duplo)
   navloom type "E-mail" "ana@teste.com" --clear [--submit]
   navloom type "Senha" --secret-env APP_SENHA     # valor vem da variável; o roteiro guarda só o nome
   navloom scroll down [--in e20]     # rolagem dentro do contêiner, gravada em fração da tela
   navloom swipe 0.5 0.8 0.5 0.3 250  # arrasto livre, frações da tela e ms
   navloom swipe left                 # arrasto pelo meio da tela: left|right|up|down (carrossel, páginas)
   navloom back | navloom key enter | navloom goto <tela>
   ```
4. **Pare:** `navloom rec stop` escreve `flows/<data-hora>-<nome>.json` e `.md`.
5. **Nomeie e descreva as telas novas** (`[NOVA]` na saída). O id vem do cabeçalho da tela; troque quando não descrever a tela:
   ```sh
   navloom name medicao "Medição do botijão"          # renomeia tela, arquivos, arestas e roteiros
   navloom note medicao-do-botijao "Mede o gás pelo som da batida"
   navloom note medicao-do-botijao "Começa a ouvir o microfone" --element e4
   ```
   Escreva só o que observou. Regra de negócio em dúvida vira pergunta, não suposição.
6. **Feche** com o caminho do roteiro e das fichas, e diga como refazer: `navloom replay <id>` (skill navloom-replay).

## Ler a saída

```
painel (tap "Medir agora")  →  TELA medicao-posicionar [NOVA]  "Posicione o celular"
  activity=.MainActivity  tipo=screen  teclado=não
CLICÁVEIS (? = não explorado, → = destino conhecido):
  e3   button "Começar" ?
  e5   item   "Botijão 13 kg" (1 de 4 itens parecidos) → detalhe
  e6   input  "Peso" (digitar)
ROLAGEM:  e9 lista vertical
TEXTO (não clicável): Encoste o celular no botijão | ...
```

- `eN` vale só para a última tela mostrada. `?` = nunca tocado. `tipo=dialog` é diálogo; `FORA DO APP` é janela de outro app (feche com `back`).
- Itens parecidos de uma lista aparecem uma vez; `navloom observe --all` mostra todos.

## Regras

- **Segredos** (senha, código, CPF, cartão): não peça o valor no chat nem digite. Peça para a pessoa exportar a variável no terminal dela e use `--secret-env VAR`; sem a variável, pare e diga o que falta.
- **Ações sensíveis** (excluir, pagar, cancelar, enviar, sair): pergunte antes com opções (`[Tocar] [Pular]`).
- Telas que só mudam o conteúdo (nome do produto no título) são uma tela só. Se o navloom criou duas, avise a pessoa no resumo (ainda não há `merge`).
- Lento? Cada captura do Android leva ~2 s (é o `uiautomator dump`). `NAVLOOM_FAST=1` captura uma vez só por ação, quando a tela não tem animação.

## O que fica gravado

- `flows/<id>.json` e `.md`: passos com `target` (chave, `rid`, rótulo, tipo, caminho na árvore `path` e classes dos ancestrais `tree`); `point` em fração da tela só quando não há componente; rolagens com `start`/`end` em fração, `ms` e `in` (o contêiner).
- `screens/<id>.md` (YAML no topo, tabelas no corpo), `screens/<id>.jpg` na primeira visita, `MAP.md` com o grafo.
- `screens.tsv`, `edges.tsv`, `screens/<id>.sig|.scr`: dados do reconhecimento. Versione tudo menos `.navloom/`.
