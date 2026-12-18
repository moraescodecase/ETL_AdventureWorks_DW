# Data Warehouse e BI de vendas: Adventure Works

![SQL Server](https://img.shields.io/badge/SQL%20Server-2019%2B-CC2927?logo=microsoftsqlserver&logoColor=white)
![SSIS](https://img.shields.io/badge/ETL-SSIS-0078D4)
![SSAS](https://img.shields.io/badge/OLAP-SSAS%20MDX%20%2B%20DAX-5C2D91)
![SSRS](https://img.shields.io/badge/Dashboard-SSRS-107C10)

Solução de Business Intelligence de ponta a ponta sobre o banco de exemplo **AdventureWorks2022**, da Microsoft: modelagem dimensional, ETL com SSIS, camada semântica em SSAS (multidimensional e tabular) e dashboard executivo em SSRS.

Desenvolvida como **Projeto de Bloco de BI e Data Warehousing** na faculdade **Infnet**.

![Dashboard executivo de vendas](docs/dashboard.png)

## Problema de negócio

A Adventure Works Cycles, fabricante fictícia de bicicletas, precisa acompanhar suas vendas sem consultar diretamente o banco transacional. O projeto responde a perguntas como:

- Quais categorias de produto concentram a receita?
- Como se comparam as vendas online e as de revenda, por região e território?
- Qual é a margem por ano, canal e produto?

## Arquitetura

```mermaid
flowchart LR
    A[(AdventureWorks2022<br/>OLTP)] -->|SSIS| B[(DW_AdventureWorksBI<br/>esquema estrela)]
    B --> C[SSAS Multidimensional<br/>MDX]
    B --> D[SSAS Tabular<br/>DAX]
    B --> E[Dashboard SSRS]
```

## Modelo dimensional

Esquema estrela com a fato `fact.FatoVendas` (uma linha por item de pedido) e cinco dimensões: `DimData`, `DimCliente`, `DimProduto`, `DimTerritorio` e `DimCanalVenda`.

![Modelo estrela na visão de dados do SSAS](docs/modelo_estrela.png)

Decisões de modelagem física:

- **Particionamento anual** da tabela fato.
- **Clustered columnstore** na fato, com compressão de arquivamento na partição mais antiga.
- **Compressão de página** nas dimensões e índices únicos nas chaves de negócio.
- **Chaves estrangeiras**, restrição `CHECK` e membros "desconhecido" para evitar chaves nulas.

## ETL (SSIS)

**Pacote mestre**, executado com sucesso:

![Pacote mestre do SSIS](docs/ssis_pacote_mestre.png)

**Carga de dimensão:** o Lookup separa registros novos (inserção) dos existentes (atualização).

![Data flow da DimProduto](docs/ssis_dimproduto.png)

**Carga da fato:** 121.317 linhas passam pelos quatro Lookups de chaves substitutas.

![Data flow da FatoVendas](docs/ssis_fatovendas.png)

| Pacote | O que faz |
|---|---|
| `Pkg_00_Master` | Orquestra os demais pacotes, na ordem |
| `Pkg_01_DimData` | Gera o calendário de 2011 a 2014 |
| `Pkg_02_DimCliente` | Carrega clientes (pessoas e lojas) |
| `Pkg_03_DimProduto` | Carrega produtos, com categoria e subcategoria |
| `Pkg_04_DimTerritorio` | Carrega territórios de venda |
| `Pkg_05_FatoVendas` | Recarrega a fato, buscando as chaves substitutas por Lookup |

As dimensões de cliente, produto e território inserem registros novos e sobrescrevem os existentes (SCD tipo 1). A fato é truncada e recarregada a cada execução, o que permite repetir a carga sem duplicar dados.

## Camada semântica (SSAS)

- **Multidimensional:** cubo `Cubo Vendas AW`, com medidas calculadas em MDX (margem e margem %).
- **Tabular:** modelo com dez medidas DAX, entre elas margem, pedidos distintos e ticket médio.
- **Hierarquias:** calendário, produto (categoria, subcategoria, produto), região (grupo, país, território) e tipo de cliente.

## Resultados

| Indicador | Valor |
|---|---|
| Linhas na tabela fato | 121.317 |
| Pedidos distintos | 31.465 |
| Receita líquida | 109.846.379,87 |
| Custo total | 100.474.557,87 |
| Margem | 9.371.822,00 (8,53%) |

Os valores vêm da base AdventureWorks e estão em dólares (US$). No dashboard, margens negativas aparecem em vermelho. A imagem do dashboard acima é de uma versão anterior do relatório: ela ainda mostra o rótulo "R$" e margens negativas em verde.

### Validação da carga

As consultas no fim de `Scripts_SQL/AdventureWorks_ETL_Carga.sql` comparam a contagem de linhas e a receita líquida entre a origem e o Data Warehouse, e contam fatos com chave desconhecida.

![Receita líquida por categoria](docs/receita_categoria.png)

![Margem por ano e canal](docs/margem_canal.png)

Os dois gráficos usam os valores do dashboard e são gerados por `docs/gerar_graficos.py`.

Alguns pontos que o dashboard mostra:

- **Bikes** responde por cerca de 86% da receita líquida.
- O canal **online** teve margem entre 37% e 41% ao ano.
- O canal de **revenda** teve margem negativa de 2012 a 2014.

## Limitações

- O custo usa o **custo padrão atual** do produto (`Production.Product.StandardCost`) para todos os anos. Usar o histórico (`Production.ProductCostHistory`) mudaria as margens.
- O calendário é fixo, de 2011 a 2014.
- A coluna de feriados existe, mas não é preenchida.

## Estrutura do repositório

| Pasta | Conteúdo |
|---|---|
| `Scripts_SQL/` | Criação do Data Warehouse e consultas usadas no ETL |
| `ETL_AdventureWorks_DW/` | Projeto SSIS |
| `SSAS_AdventureWorksBI/` | Cubo multidimensional |
| `SSAS_Tabular_AdventureWorksBI/` | Modelo tabular |
| `SSRS_Dashboard_AdventureWorksBI/` | Relatório do dashboard |
| `docs/` | Imagens usadas neste README |

## Como executar

**Pré-requisitos**

- SQL Server 2019 ou superior, com o banco [AdventureWorks2022](https://learn.microsoft.com/sql/samples/adventureworks-install-configure)
- Analysis Services (modos multidimensional e tabular) e Reporting Services
- Visual Studio com as extensões de Integration, Analysis e Reporting Services
- SQL Server Native Client 11, usado pelas conexões do SSIS

**Passos**

1. Execute `Scripts_SQL/DW_AdventureWorksBI_Criacao.sql` para criar o Data Warehouse.
2. Abra a solução do SSIS e execute `Pkg_00_Master.dtsx`.
3. Implante e processe o projeto SSAS multidimensional.
4. Implante e processe o modelo tabular.
5. Publique o relatório no Report Server.

As conexões apontam para `localhost`; ajuste-as se o seu servidor for outro. O arquivo `AdventureWorks_ETL_Carga.sql` é uma referência das consultas dos pacotes e não deve ser executado por inteiro.

## Outros projetos

- [Análise de tráfego nos pedágios federais com Python (ANTT, 2025)](https://github.com/moraescodecase/analise-trafego-pedagio-2025-ANTT)

## Autor

João Paulo Moraes, [@moraescodecase](https://github.com/moraescodecase)
