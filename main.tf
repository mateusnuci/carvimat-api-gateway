data "aws_lambda_function" "this" {
  for_each      = var.services
  function_name = each.value.lambda_function_name
}

locals {
  http_methods = ["get", "put", "post", "delete", "patch", "head"]

  specs = {
    for name, svc in var.services :
    name => yamldecode(file("${path.module}/${svc.openapi_file}"))
  }

  # Integração proxy: o gateway só encaminha; a Lambda roteia, valida e autentica.
  integration = {
    for name, svc in var.services : name => {
      type                = "aws_proxy"
      httpMethod          = "POST"
      uri                 = data.aws_lambda_function.this[name].invoke_arn
      passthroughBehavior = "when_no_match"
      timeoutInMillis     = 29000
    }
  }

  # Junta os paths de todos os contratos e injeta a integração em cada operação.
  # Cada path ganha também OPTIONS (preflight CORS), respondido pela própria Lambda.
  paths = merge([
    for name, spec in local.specs : {
      for path, item in spec.paths : path => merge(
        { for key, value in item : key => value if !contains(local.http_methods, key) },
        {
          for method, op in item : method => merge(op, {
            "x-amazon-apigateway-integration" = local.integration[name]
          }) if contains(local.http_methods, method)
        },
        {
          options = {
            summary                           = "CORS preflight"
            responses                         = { "204" = { description = "Preflight" } }
            "x-amazon-apigateway-integration" = local.integration[name]
          }
        }
      )
    }
  ]...)

  all_paths = flatten([for spec in local.specs : keys(spec.paths)])

  # securitySchemes fica de fora: o token é validado pelas Lambdas, não pelo gateway.
  components = {
    for section in ["schemas", "parameters", "responses"] :
    section => merge([for spec in local.specs : try(spec.components[section], {})]...)
  }

  body = jsonencode({
    openapi    = "3.0.1"
    info       = { title = "${var.project}-api", version = "1.0.0" }
    paths      = local.paths
    components = local.components
  })
}

resource "aws_api_gateway_rest_api" "this" {
  name              = "${var.project}-api"
  description       = "API única do app (rotas geradas a partir de openapi/*.yaml)"
  body              = local.body
  put_rest_api_mode = "overwrite"
  fail_on_warnings  = false

  endpoint_configuration {
    types = ["REGIONAL"]
  }

  lifecycle {
    precondition {
      condition     = length(local.all_paths) == length(distinct(local.all_paths))
      error_message = "Há o mesmo path em mais de um contrato OpenAPI."
    }
  }
}

resource "aws_api_gateway_deployment" "this" {
  rest_api_id = aws_api_gateway_rest_api.this.id

  triggers = {
    redeploy = sha1(local.body)
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_api_gateway_stage" "this" {
  rest_api_id   = aws_api_gateway_rest_api.this.id
  deployment_id = aws_api_gateway_deployment.this.id
  stage_name    = var.stage_name
}

resource "aws_api_gateway_method_settings" "all" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  stage_name  = aws_api_gateway_stage.this.stage_name
  method_path = "*/*"

  settings {
    metrics_enabled        = true
    throttling_rate_limit  = var.throttling_rate_limit
    throttling_burst_limit = var.throttling_burst_limit
  }
}

# Erros gerados pelo próprio gateway (rota inexistente, throttling...) também com CORS,
# senão o Flutter web só vê "CORS error".
resource "aws_api_gateway_gateway_response" "cors" {
  for_each      = toset(["DEFAULT_4XX", "DEFAULT_5XX"])
  rest_api_id   = aws_api_gateway_rest_api.this.id
  response_type = each.value

  response_parameters = {
    "gatewayresponse.header.Access-Control-Allow-Origin"  = "'${var.cors_allow_origin}'"
    "gatewayresponse.header.Access-Control-Allow-Headers" = "'Authorization,Content-Type'"
  }
}

resource "aws_lambda_permission" "apigw" {
  for_each      = var.services
  statement_id  = "AllowInvokeFrom-${aws_api_gateway_rest_api.this.id}"
  action        = "lambda:InvokeFunction"
  function_name = data.aws_lambda_function.this[each.key].function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.this.execution_arn}/*/*"
}
