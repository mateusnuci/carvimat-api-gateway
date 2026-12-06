# carvimat-api-gateway

API Gateway (REST) único do app, em Terraform. As rotas vêm dos contratos OpenAPI em
`openapi/`; cada contrato é ligado à sua Lambda por integração `aws_proxy`.

```
openapi/fitness.yaml  ->  Lambda Fitness
openapi/users.yaml    ->  Lambda Users   (quando existir)
openapi/agent.yaml    ->  Lambda Agent   (quando existir)
```

## Arquivos

| arquivo            | o que tem |
|--------------------|-----------|
| `providers.tf`     | versão do Terraform, provider AWS, tags padrão, backend (local por enquanto) |
| `variables.tf`     | entradas: região, stage, serviços (contrato + Lambda), throttling, CORS |
| `terraform.tfvars` | valores deste ambiente |
| `main.tf`          | REST API (`aws_api_gateway_rest_api` com `body` = contratos unidos), deployment, stage, throttling, CORS dos erros do gateway, permissão de invocação das Lambdas |
| `outputs.tf`       | `invoke_url`, `api_id`, `execution_arn`, rotas publicadas |

## Como funciona

- Os contratos ficam **limpos** (só documentação). O `main.tf` lê cada YAML, injeta
  `x-amazon-apigateway-integration` em toda operação, adiciona `OPTIONS` (CORS) em cada path
  e junta tudo num único `body`.
- O gateway **não valida token nem body**: só encaminha. Autenticação (JWT), validação e
  roteamento fino continuam nas Lambdas.
- Qualquer mudança em um contrato muda o hash do `body` e gera um novo deployment.
- Dois contratos com o mesmo path fazem o `plan` falhar (precondition).
- Nomes em `components` (ex. `Erro`) são compartilhados entre contratos: se repetirem,
  o último sobrescreve. Mantenham iguais ou usem prefixo.

## Uso

1. Preencha `lambda_function_name` em `terraform.tfvars` com o nome real da função
   (console da AWS > Lambda). A Lambda precisa já estar publicada (SAM).
2. Rode:

```bash
terraform init
terraform fmt -check
terraform validate
terraform plan
terraform apply
```

3. A URL sai em `terraform output invoke_url`, ex. `https://abc123.execute-api.sa-east-1.amazonaws.com/v1`.

Para adicionar uma Lambda: coloque o contrato em `openapi/<nome>.yaml` e um item em
`services` no `terraform.tfvars`.

## Próximos passos

- Fixar `FunctionName` nos templates SAM (ex. `carvimat-fitness`) para o tfvars não depender
  do sufixo aleatório.
- Remover a API provisória (`FitnessApi`) do `template.yaml` da Fitness quando esta estiver no ar.
- Backend S3 para o estado, se mais de uma pessoa for rodar `apply`.
