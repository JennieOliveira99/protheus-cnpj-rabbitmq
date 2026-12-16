#include 'totvs.ch'
#include 'protheus.ch'

// Loop que consulta o CNPJ a cada 30 segundos e escreve o resultado no console
#define JOB_INTERVALO 30000 

user function JobCNPJ()
    local oCNPJ   := nil
    local oJSON   := nil
    local cCNPJ   := '03250699000136'
    local cSit    := ''
    local nTent   := 0

    RpcSetType(3)
    if !RpcSetEnv('99', '01')
        conout('[JOBCNPJ] Falha ao preparar o ambiente')
        return
    endif

    // evita duas instancias do job rodando ao mesmo tempo
    if !LockByName('JOBCNPJ', .t., .f.)
        conout('[JOBCNPJ] Ja existe uma instancia em execucao')
        RpcClearEnv()
        return
    endif

    conout('[JOBCNPJ] Iniciado')

    // cria o objeto uma vez so e reaproveita no loop
    oCNPJ := CNPJws():new()

    while !KillApp()
        nTent++

        begin sequence
            if oCNPJ:consultarCNPJ(cCNPJ)
                oJSON := oCNPJ:getResponse()

                if oJSON != nil
                    cSit := cValToChar(oJSON['estabelecimento']['situacao_cadastral'])
                    conout('[JOBCNPJ] #' + cValToChar(nTent) + ' ' + cCNPJ + ' situacao: ' + cSit)

                    // aqui entra a sua regra: gravar em tabela, enviar e-mail se mudou etc.
                else
                    conout('[JOBCNPJ] #' + cValToChar(nTent) + ' resposta vazia')
                endif
            else
                conout('[JOBCNPJ] #' + cValToChar(nTent) + ' erro: ' + oCNPJ:getError())
            endif
        recover
            conout('[JOBCNPJ] Excecao na consulta #' + cValToChar(nTent))
        end sequence

        Sleep(JOB_INTERVALO)
    enddo

    FreeObj(oCNPJ)
    UnLockByName('JOBCNPJ', .t., .f.)
    conout('[JOBCNPJ] Finalizado')
    RpcClearEnv()
return
