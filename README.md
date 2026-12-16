# Integração Protheus × CNPJ.ws × RabbitMQ

Integração do ERP Protheus (ADVPL) com a API **CNPJ.ws**, para consultar dados cadastrais de empresas, e com o **RabbitMQ**, para trafegar pedidos de consulta por fila.

> **Status atual:** a consulta à API e a fila funcionam como partes independentes. O job ainda **não** lê os CNPJs da fila (veja [Próximos passos](#próximos-passos)).

## Sumário

- [Visão geral](#visão-geral)
- [Estrutura dos fontes](#estrutura-dos-fontes)
- [Requisitos](#requisitos)
- [Parâmetros (SX6)](#parâmetros-sx6)
- [Como o RabbitMQ funciona](#como-o-rabbitmq-funciona)
- [Preparação do RabbitMQ](#preparação-do-rabbitmq)
- [Como executar](#como-executar)
- [Como a consulta de CNPJ funciona](#como-a-consulta-de-cnpj-funciona)
- [Problemas comuns](#problemas-comuns)
- [Próximos passos](#próximos-passos)
- [Ferramentas utilizadas](#ferramentas-utilizadas)

## Visão geral

O projeto é formado por:

- **Consulta de CNPJ:** uma classe que chama a API, trata a resposta e registra os erros.
- **Job:** rotina em segundo plano que consulta um CNPJ a cada 30 segundos e mostra a situação cadastral no console.
- **Mensageria:** uma classe que publica e consome mensagens no RabbitMQ.
- **Testes manuais:** duas rotinas para validar a consulta e a fila separadamente.

**Fluxo da consulta**

```
TSTCNPJ ou JOBCNPJ → classe CNPJws → API CNPJ.ws → resposta JSON → tela ou console
```

**Fluxo da fila**

```
TSTRABBIT → classe RabbitMQ → fila cnpj.consultar → leitura da mensagem → tela e console
```

O Protheus se comunica com o RabbitMQ pela **API HTTP de gerenciamento (porta 15672)**, e não pelo protocolo AMQP.

## Estrutura dos fontes

| Fonte | Papel |
|---|---|
| `CNPJws.prw` | Classe que fala com a API CNPJ.ws: `consultarCNPJ()`, `getResponse()`, `getError()`. É o motor do projeto. |
| `RabbitMQ.prw` | Classe que fala com o RabbitMQ: `publicar()` coloca uma mensagem na fila, `consumir()` tira uma. |
| `TSTCNPJ.prw` | Teste manual de uma consulta; mostra a razão social numa janela. |
| `TSTRABBIT.prw` | Teste da fila: publica, pausa para conferência no painel e consome a mensagem. |
| `JOBCNPJ.prw` | Loop que consulta o CNPJ a cada 30 segundos e escreve o resultado no console. |

## Requisitos

- Ambiente Protheus com AppServer, SmartClient e permissão para compilar fontes no RPO.
- Empresa `99` e filial `01` disponíveis no ambiente (usadas pelo job).
- RabbitMQ (com Erlang) e o plugin de gerenciamento habilitado, na porta `15672`:
  ```
  rabbitmq-plugins enable rabbitmq_management
  ```
- Acesso à internet a partir do AppServer, para chamar a API CNPJ.ws.
- Opcional: token da API comercial do CNPJ.ws. Sem token, é usada a API pública, limitada a **3 consultas por minuto por IP**.

## Parâmetros (SX6)

Todos são opcionais; sem cadastro, vale o padrão.

| Parâmetro | Para que serve | Padrão |
|---|---|---|
| `CN_TOKEN` | Token da API comercial | vazio (API pública) |
| `CN_VERBO` | Liga o registro detalhado no console | `.T.` |
| `RB_URL` | Endereço da API do RabbitMQ | `http://localhost:15672` |
| `RB_USER` | Usuário do RabbitMQ | `guest` |
| `RB_PASS` | Senha do RabbitMQ | `guest` |

## Como o RabbitMQ funciona

Analogia com o correio:

- **Fila (queue):** a caixa de correio, que guarda as mensagens em ordem.
- **Publicar:** colocar uma carta na caixa.
- **Consumir:** tirar a carta da caixa para tratá-la.
- **Exchange:** o carteiro, que decide em qual caixa a carta entra. O código usa a `amq.default`, que entrega na fila com o mesmo nome do `routing_key`. Por isso `publicar('cnpj.consultar', ...)` cai na fila `cnpj.consultar`.

## Preparação do RabbitMQ

O painel fica em <http://localhost:15672>.

### 1. Criar a fila

1. Aba **Queues and Streams** → seção **Add a new queue**.
2. Preencha:
   - **Type:** Classic
   - **Name:** `cnpj.consultar`
   - **Durability:** Durable (a fila sobrevive a um reinício do serviço)
3. Clique em **Add queue**. A fila aparece na lista com 0 mensagens.

### 2. Publicar a primeira mensagem

1. Clique no nome da fila `cnpj.consultar` → seção **Publish message**.
2. Preencha:
   - **Delivery mode:** `2 - Persistent`
   - **Payload:** `{"cnpj":"03250699000136"}` (somente o JSON)
3. Clique em **Publish message**. O painel confirma com "Message published".

### 3. Ler a mensagem

Na página da fila, abra **Get messages**:

- **Ack mode: Nack message requeue true** → só espia; a mensagem volta para a fila.
- **Automatic ack** → a mensagem é consumida e removida.

### 4. O mesmo pelo Postman (API HTTP)

Use **Basic Auth** com `guest` / `guest` em todas as requisições.

**Publicar**

```
POST http://localhost:15672/api/exchanges/%2F/amq.default/publish
```

```json
{
  "properties": {"delivery_mode": 2},
  "routing_key": "cnpj.consultar",
  "payload": "{\"cnpj\":\"03250699000136\"}",
  "payload_encoding": "string"
}
```

Resposta esperada: `{"routed": true}`. Se vier `false`, o routing key não bate com o nome da fila.

**Ler**

```
POST http://localhost:15672/api/queues/%2F/cnpj.consultar/get
```

```json
{"count": 1, "ackmode": "ack_requeue_true", "encoding": "auto"}
```

Com `ack_requeue_true` a mensagem fica na fila; com `ack_requeue_false` ela é removida.

## Como executar

### Preparação

Compile primeiro as classes (`CNPJws` e `RabbitMQ`) e depois as demais rotinas.

### Testar a consulta

Execute `U_TSTCNPJ` pelo menu. O esperado é uma janela com a razão social. A rotina usa o modo de teste (API pública, sem token, log ligado).

### Testar a fila

1. No painel, abra a fila `cnpj.consultar` e confira se **Ready** está em 0 (use **Purge** se houver mensagens antigas).
2. Execute `U_TSTRABBIT` pelo menu. A rotina publica a mensagem e abre a janela "Passo 1 - publicar". **Não clique em OK ainda.**
3. No navegador, atualize a página da fila: **Ready** deve estar em **1**.
4. Volte ao Protheus e clique em **OK**. A rotina consome a mensagem e mostra o conteúdo `{"cnpj":"03250699000136"}`.
5. No painel, **Ready** volta para **0**, pois `consumir()` remove a mensagem.

No console do AppServer aparecem as linhas:

```
[TSTRABBIT] Mensagem publicada na fila cnpj.consultar
[TSTRABBIT] Mensagem lida: {"cnpj":"03250699000136"}
```

### Executar o job

Configure no `appserver.ini`, trocando o nome do ambiente, e reinicie o AppServer:

```ini
[ONSTART]
jobs=HTTPJOB,JOBCNPJ
RefreshRate=30

[HTTPJOB]
MAIN=HTTP_START
ENVIRONMENT=AMBTST

[JOBCNPJ]
MAIN=U_JOBCNPJ
ENVIRONMENT=AMBTST
```

As mensagens aparecem no console com o prefixo `[JOBCNPJ]`.

O job:

- prepara o próprio ambiente (`RpcSetEnv`);
- usa um bloqueio (`LockByName`) para impedir duas execuções ao mesmo tempo;
- encerra o laço quando o servidor pede a finalização (`KillApp`).

## Como a consulta de CNPJ funciona

1. **Criação do objeto.** `CNPJws():new()` lê o token. Sem token, usa `https://publica.cnpj.ws`; com token, usa `https://comercial.cnpj.ws` e o envia no cabeçalho `x_api_token`.
2. **Chamada.** `consultarCNPJ()` limpa o resultado anterior e faz um `GET` em `/cnpj/` seguido do número do CNPJ.
3. **Tratamento.** A resposta é decodificada, perde os acentos, tem os campos nulos substituídos por texto em branco, o campo `self` é renomeado para `_self` e o resultado é convertido em `JsonObject`.
4. **Retorno.** O método devolve `.T.` ou `.F.`. Em caso de sucesso, `getResponse()` entrega o JSON; em caso de falha, `getError()` entrega host, operação, código HTTP e mensagem.

## Problemas comuns

| Sintoma | O que verificar |
|---|---|
| HTTP 429 | Limite da API pública excedido. O job já faz 2 consultas por minuto; testes manuais ao mesmo tempo podem estourar o limite. |
| `routed: false` | A fila não existe ou o nome está diferente da routing key. |
| HTTP 401 no RabbitMQ | Usuário ou senha incorretos (`RB_USER` e `RB_PASS`). |
| Falha de conexão na porta 15672 | Serviço parado, plugin de gerenciamento desabilitado ou `RB_URL` errada. `localhost` só funciona se o RabbitMQ estiver na mesma máquina do AppServer. |
| Falha ao preparar o ambiente | Confira empresa e filial informadas no `RpcSetEnv`. |

## Próximos passos

- [ ] **Integrar fila e consulta:** o job passar a consumir a fila `cnpj.consultar` e consultar o CNPJ recebido, no lugar do número fixo no código.
- [ ] **Tela de entrada:** rotina com modal (`ParamBox`) para informar o CNPJ e publicá-lo na fila.
- [ ] **Gravar o resultado:** hoje ele é apenas exibido; salvar em uma tabela do Protheus (e, depois, atualizar a SA1).
- [ ] **Não perder mensagens:** `consumir()` remove a mensagem no momento da leitura. Se a consulta falhar depois, é preciso publicá-la novamente, por exemplo em uma fila de erros (`cnpj.erro`).
- [ ] **Respeitar o limite da API:** manter um intervalo mínimo de 20 segundos entre consultas na API pública.

## Ferramentas utilizadas

| Ferramenta | Uso no projeto |
|---|---|
| Protheus / ADVPL | Onde as rotinas são escritas e executadas. |
| FWRest | Classe nativa usada para as chamadas HTTP. |
| JsonObject | Classe nativa usada para ler e montar JSON. |
| CNPJ.ws | API que devolve os dados da empresa. |
| RabbitMQ 4.4.2 / Erlang 27.3 | Servidor de filas de mensagens. |
| Postman | Testes da API do RabbitMQ fora do Protheus. |
