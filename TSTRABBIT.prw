#include 'totvs.ch'
#include 'protheus.ch'

/*/{Protheus.doc} TSTRABBIT
Teste manual da classe RabbitMQ: publica uma mensagem, pausa para voce
conferir no painel do RabbitMQ, e depois consome a mesma mensagem.

Antes de rodar: crie a fila 'cnpj.consultar' no painel (Queues > Add queue).
Chame pelo menu customizado, igual ao TSTCNPJ (o ambiente ja esta aberto).
/*/
user function TSTRABBIT()
    local oRabbit := RabbitMQ():new()
    local cFila   := 'cnpj.consultar'
    local cMsg    := '{"cnpj":"03250699000136"}'
    local cLido   := ''

    // PASSO 1: publicar
    if !oRabbit:publicar(cFila, cMsg)
        conout('[TSTRABBIT] Erro ao publicar: ' + oRabbit:getError())
        msgStop(oRabbit:getError(), 'Erro ao publicar')
        return
    endif

    conout('[TSTRABBIT] Mensagem publicada na fila ' + cFila)
    msgInfo('Mensagem publicada. Abra http://localhost:15672 > Queues > ' + cFila + ;
            ' e confira Ready = 1. Depois clique OK para consumir.', 'Passo 1 - publicar')

    // PASSO 2: consumir (isto REMOVE a mensagem da fila)
    cLido := oRabbit:consumir(cFila)

    if !empty(oRabbit:getError())
        conout('[TSTRABBIT] Erro ao consumir: ' + oRabbit:getError())
        msgStop(oRabbit:getError(), 'Erro ao consumir')
    elseif empty(cLido)
        msgInfo('Fila vazia, nada para ler.', 'Passo 2 - consumir')
    else
        conout('[TSTRABBIT] Mensagem lida: ' + cLido)
        msgInfo(cLido, 'Passo 2 - mensagem lida da fila')
    endif

    FreeObj(oRabbit)
return
