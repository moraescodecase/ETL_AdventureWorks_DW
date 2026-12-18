/* =====================================================================
   Projeto : Data Warehouse AdventureWorks BI (TP3 - Projeto de Bloco BI/DW)
   Origem  : AdventureWorks2022 (banco de exemplo oficial da Microsoft)
   Destino : DW_AdventureWorksBI (SQL Server 2019+)
   Objetivo: Criar banco, esquema estrela, indices, particao e compressao
   ===================================================================== */
USE master;
GO
IF DB_ID(N'DW_AdventureWorksBI') IS NULL
    CREATE DATABASE DW_AdventureWorksBI COLLATE Latin1_General_100_CI_AI;
GO
ALTER DATABASE DW_AdventureWorksBI SET RECOVERY SIMPLE;
GO
USE DW_AdventureWorksBI;
GO
IF SCHEMA_ID(N'dim')  IS NULL EXEC (N'CREATE SCHEMA dim');
IF SCHEMA_ID(N'fact') IS NULL EXEC (N'CREATE SCHEMA fact');
GO
/* PARTICIONAMENTO anual por DataKey (aaaammdd), RANGE RIGHT
   Os pedidos da AdventureWorks cobrem de 2011 a 2014.
   Particao 1 = ate 2011 | 2 = 2012 | 3 = 2013 | 4 = 2014 | 5 = 2015 em diante */
IF NOT EXISTS (SELECT 1 FROM sys.partition_functions WHERE name = N'pf_DataKeyAno')
    CREATE PARTITION FUNCTION pf_DataKeyAno (INT)
    AS RANGE RIGHT FOR VALUES (20120101, 20130101, 20140101, 20150101);
IF NOT EXISTS (SELECT 1 FROM sys.partition_schemes WHERE name = N'ps_DataKeyAno')
    CREATE PARTITION SCHEME ps_DataKeyAno
    AS PARTITION pf_DataKeyAno ALL TO ([PRIMARY]);
GO
/* DIMENSOES */
CREATE TABLE dim.DimData (
    DataKey        INT          NOT NULL,
    DataCompleta   DATE         NOT NULL,
    Ano            SMALLINT     NOT NULL,
    Trimestre      TINYINT      NOT NULL,
    Mes            TINYINT      NOT NULL,
    NomeMes        VARCHAR(15)  NOT NULL,
    Dia            TINYINT      NOT NULL,
    DiaSemana      TINYINT      NOT NULL,
    NomeDiaSemana  VARCHAR(15)  NOT NULL,
    FimDeSemana    BIT          NOT NULL,
    Feriado        BIT          NOT NULL DEFAULT 0,
    CONSTRAINT PK_DimData PRIMARY KEY CLUSTERED (DataKey)
) WITH (DATA_COMPRESSION = PAGE);

CREATE TABLE dim.DimCliente (
    ClienteKey   INT IDENTITY(1,1) NOT NULL,
    ClienteId    INT           NOT NULL,
    NomeCliente  VARCHAR(150)  NOT NULL,
    TipoCliente  VARCHAR(20)   NOT NULL,
    NomeLoja     VARCHAR(150)  NOT NULL DEFAULT 'Nao se aplica',
    NumeroConta  VARCHAR(20)   NOT NULL,
    CONSTRAINT PK_DimCliente PRIMARY KEY CLUSTERED (ClienteKey)
) WITH (DATA_COMPRESSION = PAGE);

CREATE TABLE dim.DimProduto (
    ProdutoKey     INT IDENTITY(1,1) NOT NULL,
    ProdutoId      INT           NOT NULL,
    NumeroProduto  VARCHAR(25)   NOT NULL,
    NomeProduto    VARCHAR(100)  NOT NULL,
    Categoria      VARCHAR(50)   NOT NULL DEFAULT 'Sem categoria',
    Subcategoria   VARCHAR(50)   NOT NULL DEFAULT 'Sem subcategoria',
    Cor            VARCHAR(15)   NOT NULL DEFAULT 'Nao informada',
    Tamanho        VARCHAR(15)   NOT NULL DEFAULT 'Nao informado',
    CustoPadrao    DECIMAL(12,2) NOT NULL,
    PrecoLista     DECIMAL(12,2) NOT NULL,
    CONSTRAINT PK_DimProduto PRIMARY KEY CLUSTERED (ProdutoKey)
) WITH (DATA_COMPRESSION = PAGE);

CREATE TABLE dim.DimTerritorio (
    TerritorioKey   INT IDENTITY(1,1) NOT NULL,
    TerritorioId    INT          NOT NULL,
    NomeTerritorio  VARCHAR(50)  NOT NULL,
    CodigoPais      VARCHAR(3)   NOT NULL,
    GrupoRegiao     VARCHAR(50)  NOT NULL,
    CONSTRAINT PK_DimTerritorio PRIMARY KEY CLUSTERED (TerritorioKey)
) WITH (DATA_COMPRESSION = PAGE);

CREATE TABLE dim.DimCanalVenda (
    CanalVendaKey  INT IDENTITY(1,1) NOT NULL,
    CanalId        VARCHAR(20) NOT NULL,
    NomeCanal      VARCHAR(50) NOT NULL,
    TipoVenda      VARCHAR(30) NOT NULL,
    CONSTRAINT PK_DimCanalVenda PRIMARY KEY CLUSTERED (CanalVendaKey)
) WITH (DATA_COMPRESSION = PAGE);
GO
/* INDICES NON-CLUSTERED NAS DIMENSOES (chave de negocio) */
CREATE UNIQUE NONCLUSTERED INDEX UX_DimCliente_ClienteId
    ON dim.DimCliente (ClienteId) WITH (DATA_COMPRESSION = PAGE);
CREATE UNIQUE NONCLUSTERED INDEX UX_DimProduto_ProdutoId
    ON dim.DimProduto (ProdutoId) WITH (DATA_COMPRESSION = PAGE);
CREATE UNIQUE NONCLUSTERED INDEX UX_DimTerritorio_TerritorioId
    ON dim.DimTerritorio (TerritorioId) WITH (DATA_COMPRESSION = PAGE);
CREATE UNIQUE NONCLUSTERED INDEX UX_DimCanalVenda_CanalId
    ON dim.DimCanalVenda (CanalId) WITH (DATA_COMPRESSION = PAGE);
GO
/* MEMBROS DESCONHECIDO (chave -1) */
SET IDENTITY_INSERT dim.DimCliente ON;
INSERT dim.DimCliente (ClienteKey, ClienteId, NomeCliente, TipoCliente, NumeroConta)
VALUES (-1, -1, 'Desconhecido', 'Desconhecido', 'N/A');
SET IDENTITY_INSERT dim.DimCliente OFF;
SET IDENTITY_INSERT dim.DimProduto ON;
INSERT dim.DimProduto (ProdutoKey, ProdutoId, NumeroProduto, NomeProduto, CustoPadrao, PrecoLista)
VALUES (-1, -1, 'N/A', 'Desconhecido', 0, 0);
SET IDENTITY_INSERT dim.DimProduto OFF;
SET IDENTITY_INSERT dim.DimTerritorio ON;
INSERT dim.DimTerritorio (TerritorioKey, TerritorioId, NomeTerritorio, CodigoPais, GrupoRegiao)
VALUES (-1, -1, 'Desconhecido', 'XX', 'Desconhecido');
SET IDENTITY_INSERT dim.DimTerritorio OFF;
SET IDENTITY_INSERT dim.DimCanalVenda ON;
INSERT dim.DimCanalVenda (CanalVendaKey, CanalId, NomeCanal, TipoVenda)
VALUES (-1, 'DESCONHECIDO', 'Desconhecido', 'Desconhecido');
SET IDENTITY_INSERT dim.DimCanalVenda OFF;
INSERT dim.DimCanalVenda (CanalId, NomeCanal, TipoVenda)
VALUES ('ONLINE', 'Online', 'Venda direta ao consumidor'),
       ('REVENDA', 'Revenda', 'Venda a lojas parceiras');
INSERT dim.DimData (DataKey, DataCompleta, Ano, Trimestre, Mes, NomeMes, Dia, DiaSemana, NomeDiaSemana, FimDeSemana)
VALUES (19000101, '1900-01-01', 1900, 1, 1, 'Janeiro', 1, 1, 'Segunda', 0);
GO
/* TABELA FATO (particionada + clustered columnstore) */
CREATE TABLE fact.FatoVendas (
    VendaKey       BIGINT IDENTITY(1,1) NOT NULL,
    DataKey        INT           NOT NULL,
    ClienteKey     INT           NOT NULL,
    ProdutoKey     INT           NOT NULL,
    TerritorioKey  INT           NOT NULL,
    CanalVendaKey  INT           NOT NULL,
    NumeroPedido   VARCHAR(25)   NOT NULL,
    LinhaPedido    INT           NOT NULL,
    Quantidade     SMALLINT      NOT NULL,
    PrecoUnitario  DECIMAL(12,2) NOT NULL,
    ValorBruto     DECIMAL(14,2) NOT NULL,
    ValorDesconto  DECIMAL(14,2) NOT NULL DEFAULT 0,
    ValorLiquido   DECIMAL(14,2) NOT NULL,
    CustoTotal     DECIMAL(14,2) NOT NULL,
    DataCarga      DATETIME2(0)  NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT PK_FatoVendas PRIMARY KEY NONCLUSTERED (VendaKey, DataKey)
        ON ps_DataKeyAno (DataKey),
    CONSTRAINT FK_Fato_Data      FOREIGN KEY (DataKey)       REFERENCES dim.DimData (DataKey),
    CONSTRAINT FK_Fato_Cliente   FOREIGN KEY (ClienteKey)    REFERENCES dim.DimCliente (ClienteKey),
    CONSTRAINT FK_Fato_Produto   FOREIGN KEY (ProdutoKey)    REFERENCES dim.DimProduto (ProdutoKey),
    CONSTRAINT FK_Fato_Territ    FOREIGN KEY (TerritorioKey) REFERENCES dim.DimTerritorio (TerritorioKey),
    CONSTRAINT FK_Fato_Canal     FOREIGN KEY (CanalVendaKey) REFERENCES dim.DimCanalVenda (CanalVendaKey),
    CONSTRAINT CK_Fato_Valores   CHECK (ValorDesconto <= ValorBruto AND Quantidade > 0)
) ON ps_DataKeyAno (DataKey);
GO
CREATE CLUSTERED COLUMNSTORE INDEX CCI_FatoVendas
    ON fact.FatoVendas ON ps_DataKeyAno (DataKey);
GO
CREATE NONCLUSTERED INDEX IX_FatoVendas_NumeroPedido
    ON fact.FatoVendas (NumeroPedido) ON ps_DataKeyAno (DataKey);
GO
/* COMPRESSAO DE ARQUIVAMENTO (particao 1 = ano mais antigo, 2011) */
ALTER INDEX CCI_FatoVendas ON fact.FatoVendas
    REBUILD PARTITION = 1 WITH (DATA_COMPRESSION = COLUMNSTORE_ARCHIVE);
GO
/* VERIFICACAO */
SELECT t.name AS Tabela, i.name AS Indice, i.type_desc AS Tipo,
       p.partition_number AS Particao, p.data_compression_desc AS Compressao
FROM sys.tables t
JOIN sys.indexes i    ON i.object_id = t.object_id
JOIN sys.partitions p ON p.object_id = i.object_id AND p.index_id = i.index_id
WHERE SCHEMA_NAME(t.schema_id) IN ('dim','fact')
ORDER BY t.name, i.index_id, p.partition_number;
GO