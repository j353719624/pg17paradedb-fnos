# PostgreSQL 17 (ParadeDB 检索版) for fnOS（飞牛）

PostgreSQL 17 原生 fnOS 应用（FPK），**内置 ParadeDB pg_search 0.25.11（BM25 全文/混合检索）与 pgvector 1.0.0（向量检索）**，自包含二进制，安装零联网下载。为 [WeKnora](https://github.com/Tencent/WeKnora) 等 AI 应用的数据库底座打造，也可作为通用 PG17 实例使用。

## 特性

- **PostgreSQL 17.12**：theseus-rs 可重定位构建，全部二进制/扩展随包分发，不依赖 apt/dpkg
- **ParadeDB pg_search 0.25.11**：BM25 全文检索 + 混合查询（`shared_preload_libraries` 自动配置）
- **pgvector 1.0.0**：向量类型与 ivfflat/hnsw 索引
- **应用中心全生命周期管理**：启停/卸载保留数据/应用设置页在线调参（端口、shared_buffers、连接数、密码重置、业务库账号同步）
- **数据卷存储**：数据目录在应用数据卷，卸载默认保留
- **安装向导**：端口、超级用户密码、连接来源（localhost/ipv4/ipv6/all）、业务库与账号一键创建

## 安装

应用中心 → 手动安装 → 选择 `pg17paradedb_17.12.fpk`，按向导填写：

| 向导项 | 默认 | 说明 |
|---|---|---|
| 服务端口 | 15433 | 4-5 位数字，装机时校验占用 |
| 超级用户密码 | 必填 | ≥8 位（**仅用字母数字**，`#`/`$` 会被包管理器截断） |
| 连接来源 | localhost | 放行远程时注意强密码 |
| 业务库与账号 | 开 | 库名/账号/密码，装完即有带扩展的业务库 |

装完后 `postgres`、`template1`、业务库中均已启用 `vector` 与 `pg_search`，新建数据库从 `template1` 自动继承。

## 数据位置

- 数据目录：`/vol2/@appdata/pg17paradedb/data`
- 运行日志：`/vol2/@appdata/pg17paradedb/log/`
- 备份共享：`pg17paradedb/backup`（pg_dump 输出建议放这里）

## WeKnora 对接

应用向导直接填 `数据库名=weknora、账号=weknora`，然后在 WeKnora 侧配置：

```
DB_DRIVER=postgres
DB_HOST=127.0.0.1
DB_PORT=<向导端口>
DB_USER=weknora
DB_PASSWORD=<向导密码>
```

## 构建

见 [build/make-postgresql-tar.sh](build/make-postgresql-tar.sh)：下载 theseus-rs PG17.12 可重定位构建 → 叠加 ParadeDB pg_search / pgdg pgvector 的 .so 与 extension 文件 → 打包 `postgresql.tar.xz` 放入 `app/`，`fnpack build` 即得 FPK。

## 版本

- 17.12.0-1：PostgreSQL 17.12 + pg_search 0.25.11 + pgvector 1.0.0
- 上游：https://github.com/theseus-rs/postgresql-binaries 、https://github.com/paradedb/paradedb
- 遵循 PostgreSQL License；pg_search 为 ParadeDB AGPL 授权组件
