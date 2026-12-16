#include 'totvs.ch'
#include 'protheus.ch'

//Classe  de comunicacao com a API CNPJWS
class CNPJws //data declara atributo da classe, é uma variavel que pertence ao objeto
    data lVerb as Logical
    data cURL as String
    data cToken as String
    data cErro as String
    data cRet as String
    data oRet as String

    data aHeaders as Array
    data lRet as Logical
    //prefixo c, l, a, o é a notação húngara, o padrão de nomes do Protheus
    /*
c	caractere (string)
l	lógico (.t. / .f.)
a	array
n	numérico
o	objeto
d	data
    */


    //CONSTRUCTOR:
    //new: new é o construtor, serve para colocar os valores iniciais, como configurar uma ferramenta antes de usar
    //cria o objeto e define os valores iniciais dele: qual URL usar, se o log está ligado, e zera as variáveis de erro e retorno. Ele ainda não consulta nada.

    //declaração do método new() - informando que irá existir um construtor e quais métodos a classe terá
    method new(lTest) CONSTRUCTOR //instancia a classe("existe um construtor")
    method consoleLog(cMsg,lErro)
    method setError(oRest) //metodo para setar o erro da requisicao
    method consultarCNPJ(cCNPJ)//faz a consulta do CNPJ na API ("existe um método de consulta")
    method getResponse()//retorna a resposta da API em formato JSON ("existe um método que devolve a resposta")
    method getError()//retorna a mensagem de erro
endClass


//fora da classe
//implementação do método new()
//o método new() é chamado quando se cria o objeto, e ele inicializa os atributos do objeto
method new(lTest) class CNPJws
    //lTest é um parâmetro do método new, que indica se está em modo teste ou não. Se estiver em modo teste, o token fica vazio e a URL da API pública é usada. Se não estiver em modo teste, o token é lido do parâmetro CN_TOKEN do Protheus e a URL da API comercial é usada.
    default lTest:= .f.


    ::cToken := if(lTest, '', superGetMV('CN_TOKEN', .f., '')) //Se estiver em teste, o token fica vazio. Se não, lê o token do parâmetro CN_TOKEN do Protheus
    ::cURL := if(empty(::cToken), 'https://publica.cnpj.ws','https://comercial.cnpj.ws')//Se o token está vazio, usa a API pública, que é gratuita, Se tem token, usa a API comercial
    ::lVerb := if(lTest, .t., superGetMV('CN_VERBO', .f., .t.))//Indica se ira imprimir todas as msgs no console
    //Zera erro e retorno e assume que está tudo bem até que se prove o contrário
    ::cErro :=''
    ::cRet :=''
    ::oRet    := nil
    ::lRet := .t.
    ::aHeaders :={"Content-Type: application/json; charset=utf-8"}

    if !empty(::cToken)
        aAdd(::aHeaders, 'x_api_token: '+ allTrim(::cToken))//
    EndIf

    ::consoleLog('Classe Instanciada com SUCESSO  ')

    /*
::cToken := if(lTest, '', superGetMV('CN_TOKEN', .f., ''))


SuperGetMV: lê os parâmetros do sistema, que ficam guardados na tabela SX6 do dicionário de dados do Protheus
SINTAXE
SUPERGETMV( <nome do parâmetro>, <lHelp>, <cPadrão>, <Filial do sistema> )

Se o parâmetro não existe == devolve o valor padrão
Desempenho == guarda em cache na memória (mais rápido)
tem (3º parâmetro)

Na chamada superGetMV('CN_TOKEN', .f., ''):

'CN_TOKEN' é o nome do parâmetro.
.f. diz para não exibir o help de aviso se o parâmetro não existir.
'' é o valor padrão se ele não existir.


    */


    /*
lVerb é um interruptor de log: ele liga e desliga as mensagens que a classe escreve no console do AppServer.
::lVerb := if(lTest, .t., superGetMV('CN_VERBO', .f., .t.))


Se lTest for verdadeiro (modo teste): lVerb recebe .t. direto. Não consulta parâmetro nenhum.
Se lTest for falso (uso normal): aí sim vai ao Protheus buscar o parâmetro CN_VERBO.
o superGetMV só é executado no caso falso


    */


    //::cToken é um atalho para Self:cToken, que quer dizer "o atributo cToken deste objeto".
    //:: acessa os dados do próprio objeto.- Manipulando um atributo da classe, quando for manipular as variaveis da classe declaradas la em cim, usa-se o prefixo ::

    //Fora da classe, usa-se o nome da variável do objeto: oCNPJ:cToken

return Self // retorna ele mesmo, para que o objeto seja criado e possa ser usado. O return Self é obrigatório no método new().


//No método new nós usamos o método consoleLog, então vamos desenvolver ele agora.
//Esse método visa padronizar as mensagens emitidas pela classe.
//Caso o parâmetro CN_VERBO esteja como .T. a classe irá imprimir todas as mensagens no console.log do Protheus.

method consoleLog(cMsg, lErro) class CNPJws //criando o metodo consoleLog da classe CNPJws. Ele recebe uma mensagem e um indicador de erro
    local cLog := ''
    default cMsg := ''
    default lErro := .f.

    if ::lVerb .or. lErro
        cLog:= '[' +dtoc(date()) + ']' //date to character
        cLog+= '[' + time() + ']'
        cLog+= '----' + ProcName(1) + '----'
        cLog+= '---------' + cValToChar(ProcLine(1))+ '---------' // value to character
        cLog+= '******' + allTrim(cMsg)+ '******'
        If lErro
            ::cErro:= cLog //guarda o texto no atributo cErro (para o getError() devolver depois
            ::lRet := .f. //se houver erro, seta o atributo de erro da classe e seta o retorno como falso
        EndIf
        If ::lVerb .or. lErro
            conout(cLog)
        EndIf
    EndIf
return

/*
+ CRLF pular linha (carriage return + line feed)
+= soma ou concatena o valor da direita ao valor atual da variável à esquerda e já atribui o resultado de volta a ela
• Com números: nTotal += 5 equivale a nTotal := nTotal + 5.
• Com strings: cTexto += " item" equivale a cTexto := cTexto + " item"

cLog += '[' + time() + ']'
"acrescente em cLog um colchete aberto, a hora atual e um colchete fechado". Se a hora for 14:32:10, acrescenta [14:32:10]

--conout é um log de servidor, e a convenção é uma mensagem por linha.
    escreve um texto no console do AppServer (a tela/arquivo de log do servidor Protheus).
    Não aparece para o usuário final na tela do sistema
--time() devolve a hora atual como texto
--ProcName(1) devolve o nome de quem chamou este método (um nível acima na pilha de chamadas). Ajuda a saber de onde veio a mensagem.
--ProcLine(1) devolve o número da linha do código que chamou. É número, então precisa de cValToChar() para virar texto antes de ser colado (não dá para somar texto com número)
--allTrim() remove espaços do começo e do fim da mensagem

*/

//método setError usado pela classe para gerar as mensagens de erro
method setError(oRest, cPath) class CNPJws
    local cLog := ''
    local cAux := ''
    local cStatus := ''

    default cPath := '' //Se cPath chegou sem valor (NIL), coloque nele um texto vazio
    ::oRet := nil //Zera o objeto JSON de resposta
    ::cRet := oRest:GetResult() //pega o resultado da requisição e guarda no atributo cRet

    //se o que veio não é texto troque por vazio
    // <> diferente de
    If valType(::cRet) <> 'C'
        ::cRet := ''
    EndIf


    //Pega a mensagem de erro da conexão (GetLastError(), por exemplo "timeout"), decodifica e remove acentos.
    //Se o resultado ficou vazio (a decodificação pode falhar), tenta de novo sem o DecodeUtf8.
    //É uma estratégia de "tente do jeito ideal; se não der, tente do jeito simples".



    If !empty(::cRet)
        ::cRet := FWNoAccent(DecodeUtf8(::cRet)) //remove acentos e decodifica o UTF-8

        if empty(::cRet)
            ::cRet := FWNoAccent(oRest:GetResult()) ////FWNoAccent - Remove a acentuação de uma string
            If empty(::cRet)
                ::cRet := FWNoAccent(oRest:GetResult())
            EndIf
        EndIf
    EndIf

    cAux := FWNoAccent(DecodeUtf8(oRest:GetLastError()))
    If empty(cAux)
        cAux:= FWNoAccent(oRest:GetLastError())
    EndIf

    cStatus:= oRest:GetHTTPCode()
    cLog+= 'Host: ' + ::cURL + CRLF
    cLog+= 'Operacao: ' + ProcName(1) + ' ' + cPath + CRLF
    cLog+= 'HTTP Code: ' + cStatus + CRLF
    cLog+= 'Erro: ' + cAux + CRLF
    cLog+= 'Resultado: ' + ::cRet + CRLF

    ::consoleLog(cLog,.T.)
return

// método responsável por se comunicar com a API do CNPJ.ws, o método consultarCNPJ

method consultarCNPJ(cCNPJ) class CNPJws

    local oRest := FWRest():New(::cUrl)
    local cPath := '/cnpj/'

    //Limpa os resultados de uma consulta anterior
    ::cRet := ''
    ::oRet := nil
    ::lRet := .t.
    ::cErro := ''

    cPath+= allTrim(cCNPJ) //remove espaços do começo e do fim do CNPJ
    oRest:setPath(cPath) //seta o caminho da requisição (o CNPJ que será consultado)

    If oRest:Get(::aHeaders) //Get é o método HTTP GET, ::aHeaders é o array com o Content-Type: application/json que o new preparou
        If !empty(oRest:GetResult())//GetResult() devolve o corpo da resposta (o JSON em texto)
            ::cRet:= FWNoAccent(DecodeUtf8(oRest:GetResult())) //decodifica o resultado da requisição e remove acentos
            If empty(::cRet)
                ::cRet:= FWNoAccent(oRest:GetResult())
            EndIf
            ::cRet:= strTran(::cRet,'\/','/') //Troca \/ por / pois o JSON escapa barras (https:\/\/...)
            ::cRet:= strtran(::cRet,":null",': " "') //Campos nulos viram texto com espaço, evitando NIL mais tarde
            ::cRet:= strtran(::cRet,'"self"','"_self"') //self é palavra reservada do ADVPL; o nome fica seguro para acessar como atributo
            ::oRet:= JsonObject():new()
            ::oRet:fromJson(::cRet)
            ::lRet := .t.
            ::cErro:= ''
        Else
            ::oRet := nil
            ::cErro:= ''
            ::lRet := .t.
        EndIf
        ::consoleLog('SUCESSO  ' + cPath)
    Else
        ::setError(oRest, cPath)
    EndIf

    FreeObj(oRest) //libera da memória o objeto oRest, que já cumpriu a função
return ::lRet //devolve .t. ou .f. para quem chamou, que então sabe se deu certo

method getResponse() class CNPJws
return ::oRet

method getError() class CNPJws
return ::cErro

/*
FWRest: classe nativa do Protheus para fazer requisições HTTP
oRest é o cliente HTTP
cPath vai guardar o caminho que será acrescentado ao endereço base.


If oRest:Get(::aHeaders)
O Get devolve .t. se a chamada deu certo e .f. se falhou.
If oRest:Get(::aHeaders)


*/
