#include 'totvs.ch'

/*/{Protheus.doc} RabbitMQ
Cliente simples do RabbitMQ para ADVPL.

Fala com o RabbitMQ pela API HTTP do plugin de gerenciamento (porta 15672),
ja testada no Postman. Nao usa o protocolo AMQP.

Importante: precisa de um ambiente Protheus aberto (RpcSetEnv) antes de
instanciar, porque o construtor le parametros com SuperGetMV.

Parametros opcionais (SX6). Se nao existirem, valem os padroes entre parenteses:
  RB_URL  - endereco da API   (http://localhost:15672)
  RB_USER - usuario           (guest)
  RB_PASS - senha             (guest)

Exemplo de uso:
  oRabbit := RabbitMQ():new()
  if !oRabbit:publicar('cnpj.consultar', '{"cnpj":"03250699000136"}')
      conout(oRabbit:getError())
  endif

  Classe que sabe falar com o RabbitMQ: publicar() coloca mensagem na fila e consumir() tira uma.
/*/
class RabbitMQ
    // atributos do objeto (variaveis que pertencem a ele)
    data cUrl     as Character   // endereco base da API do RabbitMQ
    data cUser    as Character   // usuario do RabbitMQ
    data cPass    as Character   // senha do RabbitMQ
    data cVhost   as Character   // virtual host ja codificado: "/" vira %2F
    data cErro    as Character   // ultima mensagem de erro
    data aHeaders as Array       // cabecalhos HTTP enviados em toda chamada

    // metodos da classe
    method new() constructor     // monta o objeto e le a configuracao
    method publicar(cFila, cMensagem) // coloca uma mensagem na fila
    method consumir(cFila)       // le (e remove) uma mensagem da fila
    method getError()            // devolve o ultimo erro
endClass


/*/{Protheus.doc} new
Construtor: define URL, usuario, senha e os cabecalhos HTTP.
O cabecalho Authorization usa "Basic Auth": usuario:senha em Base64.
/*/
method new() class RabbitMQ
    ::cUrl   := superGetMV('RB_URL',  .f., 'http://localhost:15672')
    ::cUser  := superGetMV('RB_USER', .f., 'guest')
    ::cPass  := superGetMV('RB_PASS', .f., 'guest')
    ::cVhost := '%2F'   // vhost padrao "/" codificado para usar na URL
    ::cErro  := ''

    ::aHeaders := {}
    aAdd(::aHeaders, 'Content-Type: application/json')
    aAdd(::aHeaders, 'Authorization: Basic ' + Encode64(::cUser + ':' + ::cPass))
return Self


/*/{Protheus.doc} publicar
Coloca UMA mensagem na fila, usando a exchange padrao (amq.default),
que entrega a mensagem na fila cujo nome e igual ao routing key.

Retorna .T. se a mensagem chegou numa fila, .F. se falhou
(o motivo fica em getError()).
/*/
method publicar(cFila, cMensagem) class RabbitMQ
    local oRest  := FWRest():new(::cUrl)       // cliente HTTP nativo do Protheus
    local oBody  := JsonObject():new()         // corpo da requisicao
    local oProps := JsonObject():new()         // propriedades da mensagem
    local oResp  := JsonObject():new()         // resposta do RabbitMQ
    local cPath  := '/api/exchanges/' + ::cVhost + '/amq.default/publish'
    local cErr   := ''
    local lOk    := .f.

    ::cErro := ''

    // delivery_mode 2 = mensagem persistente (sobrevive a reinicio do RabbitMQ)
    oProps['delivery_mode'] := 2

    // monta o JSON exatamente como no teste do Postman
    oBody['properties']       := oProps
    oBody['routing_key']      := cFila
    oBody['payload']          := cMensagem
    oBody['payload_encoding'] := 'string'

    oRest:setPath(cPath)
    oRest:setPostParams(oBody:toJson())

    if oRest:post(::aHeaders)
        // resposta esperada: {"routed":true}
        cErr := oResp:fromJson(oRest:getResult())

        if !empty(cErr)
            ::cErro := 'Resposta invalida do RabbitMQ: ' + cErr
        elseif valType(oResp['routed']) == 'L'
            if oResp['routed']
                lOk := .t.
            else
                // routed = false: a mensagem nao achou fila (nome errado?)
                ::cErro := 'Mensagem nao roteada. A fila ' + cFila + ' existe?'
            endif
        else
            ::cErro := 'Resposta inesperada: ' + oRest:getResult()
        endif
    else
        ::cErro := 'HTTP ' + cValToChar(oRest:getHTTPCode()) + ' - ' + ;
                   oRest:getLastError() + ' ' + cValToChar(oRest:getResult())
    endif

    FreeObj(oRest)
    FreeObj(oBody)
    FreeObj(oProps)
    FreeObj(oResp)
return lOk


/*/{Protheus.doc} consumir
Le UMA mensagem da fila. Com ackmode "ack_requeue_false" o RabbitMQ
considera a mensagem entregue e a REMOVE da fila na hora da leitura.

Retorno:
  - texto da mensagem (payload) se havia algo na fila
  - '' (vazio) se a fila estava vazia OU se deu erro
Para saber se foi erro, confira: !empty(oRabbit:getError())
/*/
method consumir(cFila) class RabbitMQ
    local oRest := FWRest():new(::cUrl)
    local oResp := JsonObject():new()
    local cPath := '/api/queues/' + ::cVhost + '/' + cFila + '/get'
    // count 1 = pega uma mensagem por vez
    local cBody := '{"count":1,"ackmode":"ack_requeue_false","encoding":"auto"}'
    local cErr  := ''
    local aMsgs := {}
    local cMsg  := ''

    ::cErro := ''

    oRest:setPath(cPath)
    oRest:setPostParams(cBody)

    if oRest:post(::aHeaders)
        // O RabbitMQ responde uma LISTA: [] (fila vazia) ou [ {...} ].
        // Para o JsonObject ler com seguranca, embrulhamos a lista num objeto.
        cErr := oResp:fromJson('{"msgs":' + oRest:getResult() + '}')

        if !empty(cErr)
            ::cErro := 'Resposta invalida do RabbitMQ: ' + cErr
        else
            aMsgs := oResp['msgs']
            if valType(aMsgs) == 'A' .and. len(aMsgs) > 0
                cMsg := aMsgs[1]['payload']   // o texto que foi publicado
            endif
        endif
    else
        ::cErro := 'HTTP ' + cValToChar(oRest:getHTTPCode()) + ' - ' + ;
                   oRest:getLastError() + ' ' + cValToChar(oRest:getResult())
    endif

    FreeObj(oRest)
    FreeObj(oResp)
return cMsg


/*/{Protheus.doc} getError
Devolve a mensagem do ultimo erro ('' se nao houve erro).
/*/
method getError() class RabbitMQ
return ::cErro
