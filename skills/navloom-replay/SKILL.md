---
name: navloom-replay
description: Reproduzir sozinho, num app Android via adb, um roteiro gravado pelo navloom (por uma pessoa ou por um agente) - abre o app do zero, acha cada componente pela árvore (chave, resource-id, caminho, rótulo), refaz toques, rolagens proporcionais, digitação e voltar, conferindo cada tela e parando na primeira divergência. Use quando pedirem para refazer, repetir, reproduzir, rodar de novo ou testar um fluxo gravado.
---

# Reproduzir um roteiro (navloom replay)

Um comando refaz o roteiro inteiro; seu raciocínio só entra se ele parar.

Se `navloom` não existir no PATH: `<repo nav-loom-cli>/install.sh`.

## Fluxo

1. Ache o roteiro: `navloom flows` (id, quem gravou, passos, tela inicial → final, nome). Se houver vários parecidos, pergunte qual (no Cursor, `AskQuestion`).
2. Confirme que o aparelho pode ser usado (aparelho físico só com autorização) e rode:
   ```sh
   navloom replay <id>                 # abre o app do zero, como na gravação
   navloom replay <id> --keep          # parte de onde o app está
   navloom replay <id> --from 7        # recomeça do passo 7 (depois de corrigir algo)
   ```
   Cada passo imprime `[n/total] ação "rótulo" → tela`. No fim: `REFEITO: N passos em Xs` e a tela final.
3. Se parar:
   - `DIVERGIU no passo n` mostra a tela em que caiu. Diga onde esperava estar e ofereça `[Continuar daqui (--from n)] [Refazer do zero] [Parar]`. Causas comuns: dado diferente na conta, diálogo do sistema (feche com `navloom back`), passo `(incerto)` gravado errado.
   - `não achei "X"`: o componente não está na tela nem rolando 3 vezes. Veja `navloom observe --all`.
   - `PRECISA: ... NAVLOOM_SECRET_SENHA`: o passo digita um segredo. Não peça o valor no chat: a pessoa exporta a variável no terminal dela e roda o comando sugerido.
4. Relate quantos passos foram refeitos, quanto tempo levou e a tela final.

## Como o replay acha cada passo

- **Componente** (`target`): chave → `rid` + rótulo → `rid` → caminho na árvore com o mesmo tipo → rótulo → grupo de itens parecidos. Nunca coordenadas gravadas.
- **Ponto** (`point`, só quando a gravação não tinha componente): fração da tela × tamanho do aparelho atual.
- **Rolagem e arrasto**: as mesmas frações e a mesma duração da gravação (a inércia da lista fica parecida).
- **Conferência**: depois de cada passo espera a tela assentar e compara com a tela gravada (`to`); dá mais duas capturas para telas de carregamento. Rolagens não param o replay.
- **Pinça** não é refeita (o adb não faz dois dedos); o replay avisa e segue.

Mais rápido: `NAVLOOM_FAST=1 navloom replay <id>` captura a tela uma vez por passo (bom para apps sem animações longas).
