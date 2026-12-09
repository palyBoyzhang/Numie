# 私密配置目录

仅保留此说明文件。Apple `.p8`、数据库 CA、真实配置放在这里或服务器独立 Secret 目录；已加入 Git 忽略。环境变量只引用绝对文件路径，不把私钥写入源码、网页或 App。

本机 MySQL 与 SSH 配置已生成在此目录，文件权限 0600。mysql.env 为正式库运行账号，mysql-test.env 为隔离测试账号，mysql-*-migrate.env 为迁移账号；mysql-ssh.json 固定 SSH 主机密钥。mysql-server.env 供同服务器部署使用。请勿把本目录复制进 App / H5 或公开归档。
