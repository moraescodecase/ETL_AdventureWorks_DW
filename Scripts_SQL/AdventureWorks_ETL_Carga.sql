/* =====================================================================
   Projeto : Carga ETL do DW_AdventureWorksBI (TP4 - Projeto de Bloco BI/DW)
   Origem  : AdventureWorks2022      Destino: DW_AdventureWorksBI
   Uso     : consultas usadas nos componentes do pacote SSIS
   ===================================================================== */

/* ---------- 1. DimData (Execute SQL Task, banco DW_AdventureWorksBI) ---------- */
USE DW_AdventureWorksBI;
GO
WITH Calendario AS (
    SELECT CAST('2011-01-01' AS DATE) AS Dt
    UNION ALL
    SELECT DATEADD(DAY, 1, Dt) FROM Calendario WHERE Dt < '2014-12-31'
),
Base AS (
    SELECT Dt, ((DATEPART(WEEKDAY, Dt) + @@DATEFIRST - 2) % 7) + 1 AS DiaSem   -- 1=segunda ... 7=domingo
    FROM Calendario
)
INSERT dim.DimData (DataKey, DataCompleta, Ano, Trimestre, Mes, NomeMes, Dia,
                    DiaSemana, NomeDiaSemana, FimDeSemana, Feriado)
SELECT CONVERT(INT, CONVERT(CHAR(8), Dt, 112)), Dt, YEAR(Dt), DATEPART(QUARTER, Dt), MONTH(Dt),
       CHOOSE(MONTH(Dt), 'Janeiro','Fevereiro','Marco','Abril','Maio','Junho',
                         'Julho','Agosto','Setembro','Outubro','Novembro','Dezembro'),
       DAY(Dt), DiaSem,
       CHOOSE(DiaSem, 'Segunda','Terca','Quarta','Quinta','Sexta','Sabado','Domingo'),
       CASE WHEN DiaSem >= 6 THEN 1 ELSE 0 END, 0
FROM Base b
WHERE NOT EXISTS (SELECT 1 FROM dim.DimData d WHERE d.DataKey = CONVERT(INT, CONVERT(CHAR(8), b.Dt, 112)))
OPTION (MAXRECURSION 0);
GO

/* ---------- 2. Consultas de origem (OLE DB Source, banco AdventureWorks2022) ---------- */
USE AdventureWorks2022;
GO
-- 2.1 DimCliente
SELECT c.CustomerID AS ClienteId,
       CAST(COALESCE(s.Name, NULLIF(LTRIM(RTRIM(CONCAT(p.FirstName, ' ', p.LastName))), ''), 'Desconhecido') AS VARCHAR(150)) AS NomeCliente,
       CAST(CASE WHEN c.StoreID IS NOT NULL THEN 'Loja' ELSE 'Pessoa' END AS VARCHAR(20)) AS TipoCliente,
       CAST(COALESCE(s.Name, 'Nao se aplica') AS VARCHAR(150)) AS NomeLoja,
       CAST(c.AccountNumber AS VARCHAR(20)) AS NumeroConta
FROM Sales.Customer AS c
LEFT JOIN Person.Person AS p ON p.BusinessEntityID = c.PersonID
LEFT JOIN Sales.Store   AS s ON s.BusinessEntityID = c.StoreID;

-- 2.2 DimProduto
SELECT p.ProductID AS ProdutoId,
       CAST(p.ProductNumber AS VARCHAR(25)) AS NumeroProduto,
       CAST(p.Name AS VARCHAR(100)) AS NomeProduto,
       CAST(COALESCE(pc.Name, 'Sem categoria') AS VARCHAR(50)) AS Categoria,
       CAST(COALESCE(ps.Name, 'Sem subcategoria') AS VARCHAR(50)) AS Subcategoria,
       CAST(COALESCE(p.Color, 'Nao informada') AS VARCHAR(15)) AS Cor,
       CAST(COALESCE(p.Size, 'Nao informado') AS VARCHAR(15)) AS Tamanho,
       CAST(p.StandardCost AS DECIMAL(12,2)) AS CustoPadrao,
       CAST(p.ListPrice AS DECIMAL(12,2)) AS PrecoLista
FROM Production.Product AS p
LEFT JOIN Production.ProductSubcategory AS ps ON ps.ProductSubcategoryID = p.ProductSubcategoryID
LEFT JOIN Production.ProductCategory    AS pc ON pc.ProductCategoryID    = ps.ProductCategoryID;

-- 2.3 DimTerritorio
SELECT TerritoryID AS TerritorioId,
       CAST(Name AS VARCHAR(50)) AS NomeTerritorio,
       CAST(CountryRegionCode AS VARCHAR(3)) AS CodigoPais,
       CAST([Group] AS VARCHAR(50)) AS GrupoRegiao
FROM Sales.SalesTerritory;

-- 2.4 FatoVendas
SELECT CAST(YEAR(h.OrderDate) * 10000 + MONTH(h.OrderDate) * 100 + DAY(h.OrderDate) AS INT) AS DataKey,
       h.CustomerID                        AS ClienteId,
       d.ProductID                         AS ProdutoId,
       ISNULL(h.TerritoryID, -1)           AS TerritorioId,
       CAST(CASE WHEN h.OnlineOrderFlag = 1 THEN 'ONLINE' ELSE 'REVENDA' END AS VARCHAR(20)) AS CanalId,
       CAST(h.SalesOrderNumber AS VARCHAR(25)) AS NumeroPedido,
       d.SalesOrderDetailID                AS LinhaPedido,
       d.OrderQty                          AS Quantidade,
       CAST(d.UnitPrice AS DECIMAL(12,2))  AS PrecoUnitario,
       x.Bruto                             AS ValorBruto,
       x.Desconto                          AS ValorDesconto,
       CAST(x.Bruto - x.Desconto AS DECIMAL(14,2)) AS ValorLiquido,
       CAST(ROUND(d.OrderQty * COALESCE(ch.StandardCost, p.StandardCost), 2) AS DECIMAL(14,2)) AS CustoTotal
FROM Sales.SalesOrderHeader AS h
JOIN Sales.SalesOrderDetail AS d ON d.SalesOrderID = h.SalesOrderID
JOIN Production.Product     AS p ON p.ProductID    = d.ProductID
LEFT JOIN Production.ProductCostHistory AS ch
    ON ch.ProductID = d.ProductID
   AND h.OrderDate >= ch.StartDate
   AND (ch.EndDate IS NULL OR h.OrderDate <= ch.EndDate)
CROSS APPLY (SELECT CAST(d.OrderQty * d.UnitPrice AS DECIMAL(14,2)) AS Bruto,
                    CAST(ROUND(d.OrderQty * d.UnitPrice * d.UnitPriceDiscount, 2) AS DECIMAL(14,2)) AS Desconto) AS x;
GO

/* ---------- 3. Consultas de Lookup e atualizacao (banco DW_AdventureWorksBI) ---------- */
USE DW_AdventureWorksBI;
GO
SELECT ClienteKey,    ClienteId    FROM dim.DimCliente;        -- Lookup de cliente
SELECT ProdutoKey,    ProdutoId    FROM dim.DimProduto;        -- Lookup de produto
SELECT TerritorioKey, TerritorioId FROM dim.DimTerritorio;     -- Lookup de territorio
SELECT CanalVendaKey, CanalId      FROM dim.DimCanalVenda;     -- Lookup de canal

-- OLE DB Command (SCD tipo 1 - sobrescreve o valor): parametros "?" na ordem das colunas
UPDATE dim.DimCliente SET NomeCliente = ?, TipoCliente = ?, NomeLoja = ?, NumeroConta = ? WHERE ClienteId = ?;
UPDATE dim.DimProduto SET NumeroProduto = ?, NomeProduto = ?, Categoria = ?, Subcategoria = ?, Cor = ?,
                          Tamanho = ?, CustoPadrao = ?, PrecoLista = ? WHERE ProdutoId = ?;
UPDATE dim.DimTerritorio SET NomeTerritorio = ?, CodigoPais = ?, GrupoRegiao = ? WHERE TerritorioId = ?;

-- Execute SQL Task antes da carga da fato (recarga completa)
TRUNCATE TABLE fact.FatoVendas;
GO

/* ---------- 4. Validacao pos-carga ---------- */
SELECT (SELECT COUNT(*) FROM AdventureWorks2022.Sales.SalesOrderDetail) AS LinhasOrigem,
       (SELECT COUNT(*) FROM fact.FatoVendas)                           AS LinhasFato;
SELECT (SELECT CAST(SUM(LineTotal) AS DECIMAL(18,2)) FROM AdventureWorks2022.Sales.SalesOrderDetail) AS LiquidoOrigem,
       (SELECT SUM(ValorLiquido) FROM fact.FatoVendas)                                              AS LiquidoFato;
SELECT 'DimCliente' AS Tabela, COUNT(*) AS Linhas FROM dim.DimCliente
UNION ALL SELECT 'DimProduto', COUNT(*) FROM dim.DimProduto
UNION ALL SELECT 'DimTerritorio', COUNT(*) FROM dim.DimTerritorio
UNION ALL SELECT 'DimData', COUNT(*) FROM dim.DimData;
SELECT COUNT(*) AS FatosComChaveDesconhecida FROM fact.FatoVendas
WHERE ClienteKey = -1 OR ProdutoKey = -1 OR TerritorioKey = -1 OR CanalVendaKey = -1;
GO