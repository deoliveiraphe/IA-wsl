# Patch de tradução pt-BR para a UI web do Omnigent 0.26.0

A UI do Omnigent vem compilada (Vite/React minificado, sem i18n). Este patch troca
textos em inglês por português dentro dos `.js` de
`omnigent/server/static/web-ui/assets/`. Funciona **somente** na versão 0.26.0.

## Escopo
- 2843 strings em 143 arquivos: menu lateral, lista de sessões, chat (campo de mensagem,
  aprovações, erros, toasts), Configurações, Caixa de entrada, Automações/Tasks,
  Fluxos de trabalho, Projetos, diálogos de confirmação, atalhos de teclado.
- Não traduzidos: nomes de produto (Omnigent, Claude, Codex), comandos, modelos,
  chaves de API/JSON, prompts internos enviados ao agente, textos longos de exemplos
  (parte das telas de Automações), mensagens de desenvolvedor e bibliotecas (Monaco, Mermaid, etc.).
  Strings fora do mapa continuam em inglês.

## Aplicar / reverter
```bash
# depois de: uv tool install "omnigent[databricks]==0.26.0"
SP=$(ls -d ~/.local/share/uv/tools/omnigent/lib/python*/site-packages)
python3 -I apply.py "$SP/omnigent"            # aplica (idempotente; sempre parte do .orig)
python3 -I apply.py "$SP/omnigent" --display-name "Maria Silva"  # define o nome do rodapé
python3 -I apply.py "$SP/omnigent" --revert   # restaura os originais
python3 -I apply.py "$SP/omnigent" --dry-run  # só simula
```
Aborta sem alterar nada se a versão instalada != 0.26.0 ou se `node` não existir
(`--no-check` ignora a validação). Faz backup `.js.orig`, valida cada `.js` alterado com
`node --check` e mantém o original se falhar. Strings cuja contagem de ocorrências
diverge da esperada são puladas com aviso. Saída: `N strings aplicadas, M puladas`.
Depois de aplicar, faça um hard refresh (Ctrl+Shift+R) no navegador, pois os nomes de
arquivo (hash) não mudam. Reinstalar/atualizar o pacote desfaz o patch.

## Patch estrutural: ocultar o projeto do coletor de uso
Além das strings, `apply.py` tem `CODE_PATCHES` (anchor exato + contagem esperada; se
divergir, só aquele ponto é pulado, com aviso). Hoje há um ponto: no hook de projetos da
UI (`useConversations-*.js`, query `["projects"]`) é adicionado `select:` que remove os
projetos cujo nome começa com `uso1 ` (`HIDE_PREFIX`; o mesmo prefixo de
`services/usage-collector/usage_codec.py`). Efeito: o projeto some da sidebar (e
"Nenhum projeto" aparece se só existir ele), do seletor de projeto do composer/nova sessão
e da ProjectHomePage, que consomem esse hook. `select` age só na leitura do hook: o cache
do react-query continua completo, então a ponte da extensão (`projects.list`, que lê o
cache e, se vazio, faz fetch direto) ainda recebe o projeto e a aba Uso funciona.
O ⌘K não lista projetos (só ações/sessões). Se mudar o prefixo do coletor, ajuste `HIDE_PREFIX`.
Sessões que pertençam ao projeto oculto não são filtradas.

## Nome do usuário no rodapé da sidebar
A UI mostra o texto fixo `Local user` (e as iniciais do avatar, derivadas dele). Um segundo
ponto de `CODE_PATCHES` (`index-*.js`, anchor `E=r===`local`?`Local user`:r??`User``, n=1)
o troca pelo nome da pessoa: `--display-name "Nome"` ou, sem a flag, o nome completo do
GECOS do usuário Linux (campo antes da vírgula), ou o login se vazio. O nome é sanitizado
(sem caracteres de controle, espaços colapsados, máx. 64) e emitido via `json.dumps` como
string de aspas duplas, então crase, `${...}`, aspas e `\` ficam inertes. Tem precedência
sobre a tradução nesse ponto. Reexecutar com outro nome troca o nome (parte do `.orig`).

## Como funciona
Só literais de string JS (`"..."`, `'...'`, `` `...` ``) com texto exato, em contexto de
UI (propriedades como `children`, `title`, `label`, `placeholder`, `description`...;
frases com espaço; texto JSX solto após um elemento). Um tokenizador JS próprio
(strings, templates aninhados, comentários, regex) evita tocar em identificadores.
`strings.pt-BR.json` guarda `{arquivo: [{en, pt, n}]}` com `n` = ocorrências esperadas.

## Regenerar para outra versão
1. Edite `pt-BR.src.txt` (linhas `inglês => português`, mantendo `${...}` idênticos).
2. `python3 -I build_strings.py <site-packages>/omnigent` regenera o JSON contando as
   ocorrências na instalação limpa (lê o `.orig` se existir).
3. Atualize `TARGET_VERSION` em `apply.py`, teste a UI e rode `apply.py`.
Os nomes dos assets mudam a cada versão (hash): o JSON precisa ser regenerado.

## Licença
Omnigent é Apache-2.0 (Databricks). O patch não remove LICENSE/NOTICE do pacote;
os arquivos modificados são derivados do original, que continua restaurável por `--revert`.
