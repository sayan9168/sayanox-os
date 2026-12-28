# editors/ — editor support for Sayanox (.sa) files (Phase 2)

Sayanox source files (`.sa`) are first-class citizens of Sayanox OS, so
their editor support ships with the OS repository.

## VS Code (TextMate grammar)

`vscode/sayanox.tmLanguage.json` — vendored from the Sayanox language
repository (`grammars/sayanox.tmLanguage.json` in
[sayan9168/sayanox](https://github.com/sayan9168/sayanox), MIT) so the
grammar stays in sync with the language. Install it as a tiny local
extension:

```bash
mkdir -p ~/.vscode/extensions/sayan9168.sayanox/syntaxes
cp editors/vscode/sayanox.tmLanguage.json \
   ~/.vscode/extensions/sayan9168.sayanox/syntaxes/
```

with this `~/.vscode/extensions/sayan9168.sayanox/package.json`:

```json
{
  "name": "sayanox",
  "displayName": "Sayanox",
  "version": "0.1.0",
  "engines": { "vscode": "^1.60.0" },
  "contributes": {
    "languages": [
      { "id": "sayanox", "extensions": [".sa"], "aliases": ["Sayanox"] }
    ],
    "grammars": [
      {
        "language": "sayanox",
        "scopeName": "source.sayanox",
        "path": "./syntaxes/sayanox.tmLanguage.json"
      }
    ]
  }
}
```

## Vim

`vim/syntax/sayanox.vim` — hand-written keyword set matching the
language syntax (`hold`, `show`, `make`, `give`, `when`, `struct`, ...).
Install with:

```bash
mkdir -p ~/.vim/syntax
cp editors/vim/syntax/sayanox.vim ~/.vim/syntax/
```

and associate the extension, e.g. `au BufNewFile,BufRead *.sa setfiletype sayanox`
in your vimrc (or rely on ftdetect). Kate/KWrite grammar: upstream
ships only the TextMate grammar today; a Kate file can be generated
from the same keyword list later.
