#include 'totvs.ch'
#include 'protheus.ch'

// Teste manual de uma consulta, que mostra a razão social numa janela
user function TSTCNPJ()
    local oCNPJ := nil
    local oJSON := nil

    oCNPJ := CNPJws():new(.t.) // .t. = modo teste: API pública, sem token, log ligado

    if oCNPJ:consultarCNPJ('03250699000136')
        oJSON := oCNPJ:getResponse()
        if oJSON != nil
            // mostra um campo para confirmar que funcionou
            msgInfo(cValToChar(oJSON['razao_social']), 'Resultado')
        else
            msgInfo('Resposta vazia', 'Aviso')
        endif
    else
        msgStop(oCNPJ:getError(), 'Erro na consulta')
    endif

return
