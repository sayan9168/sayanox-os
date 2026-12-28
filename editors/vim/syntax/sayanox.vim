" Sayanox OS editor support (Phase 2): Vim syntax for .sa files.
" Keywords follow docs/SYNTAX.md of the Sayanox language (sayan9168/sayanox):
" hold/show/make/give/when/elif/otherwise/while/for/in/break/continue/
" struct/use and the word operators and/or/not. Types: num/str/list.
if exists("b:current_syntax")
  finish
endif

syn keyword saxKeyword hold show make give when elif otherwise while for in break continue struct use and or not true false
syn keyword saxType num str list
syn match saxComment "//.*$"
syn region saxString start='"' end='"' skip='\\"' contains=saxEscape
syn match saxEscape "\\." contained
syn match saxNumber "\<\d\+\(\.\d\+\)\?\>"
syn match saxFuncall "\<\w\+("me=e-1
syn match saxField "\.\w\+"

hi def link saxKeyword Keyword
hi def link saxType Type
hi def link saxComment Comment
hi def link saxString String
hi def link saxEscape SpecialChar
hi def link saxNumber Number
hi def link saxFuncall Function
hi def link saxField Identifier

let b:current_syntax = "sayanox"
