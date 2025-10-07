# Node-RED WASM Container Demo

WebAssembly化したNode-REDコンテナを起動し、外部からアクセスできるようにしたデモプロジェクトです。

## 🎯 概要

このプロジェクトは、DockerコンテナをWebAssembly（WASM）に変換し、ブラウザやエッジ環境で動作させる実験の一環です。[container2wasm](https://github.com/ktock/container2wasm)（c2w）を使用して、Node-RED v1.0.0をWASM化し、ローカル環境および将来的にはCloudflare Workersなどのエッジ環境での実行を目指しています。

### 達成したこと

✅ Node-RED DockerイメージをWASMに変換（226MB）  
✅ c2w-netを使用したネットワークアクセスの実現  
✅ localhost:1880でのHTTPアクセス確認  
✅ Node-RED UI、REST APIの動作確認  
✅ GitHub Codespacesでの外部公開に対応

## 🚀 クイックスタート

### 必要な環境

- Docker（linux/amd64プラットフォーム対応）
- container2wasm（c2w, c2w-net）
- 約2分の起動待ち時間

### 起動方法

```bash
cd /workspaces/node-red-edge/tools/c2w-demo-a
./run-wasm-c2w.sh
```

約2分待って、以下のメッセージが表示されたら準備完了：
```
Server now running at http://127.0.0.1:1880/
```

### アクセス方法

**ローカル環境の場合:**
```bash
# ブラウザで開く
open http://localhost:1880/

# またはコマンドラインでテスト
curl http://localhost:1880/
curl http://localhost:1880/flows
curl http://localhost:1880/settings
```

**GitHub Codespacesの場合:**
1. VSCodeの「PORTS」タブを開く
2. ポート1880を「Public」に設定
3. 表示されるURLをクリック

## 📋 技術スタック

```
┌─────────────────────────────────────┐
│  ブラウザ / curl                     │
│  http://localhost:1880               │
└──────────────┬──────────────────────┘
               │
┌──────────────▼──────────────────────┐
│  c2w-net (ポートフォワーディング)    │
│  gvisor-tap-vsock ネットワークスタック│
└──────────────┬──────────────────────┘
               │
┌──────────────▼──────────────────────┐
│  wasmtime (WASI Runtime)            │
│  WebAssembly実行環境                 │
└──────────────┬──────────────────────┘
               │
┌──────────────▼──────────────────────┐
│  Node-RED v1.0.0                    │
│  (Dockerコンテナ → WASM変換済み)     │
│  - Node.js v10.16.3                 │
│  - Express Server (port 1880)       │
└─────────────────────────────────────┘
```

## 🛠️ 詳細な構築手順

### 1. Dockerイメージのビルド

```bash
docker build --platform linux/amd64 -f Dockerfile -t node-red-test:latest .
```

シンプルなNode-RED構成（ngrokなし、ポート1880）

### 2. WASMへの変換

```bash
/workspaces/node-red-edge/tools/container2wasm/out/c2w \
  node-red-test:latest \
  node-red-test.wasm
```

- 変換時間：約3分
- 出力サイズ：226MB
- ネットワークスタック自動バンドル

### 3. c2w-netでの起動

```bash
/workspaces/node-red-edge/tools/container2wasm/out/c2w-net \
  --invoke \
  -p localhost:1880:1880 \
  node-red-test.wasm \
  --net=socket
```

**重要なオプション:**
- `--invoke`: WASMを直接実行
- `-p localhost:1880:1880`: ポートマッピング（ホスト:コンテナ）
- `--net=socket`: ネットワーク機能を有効化

## 📊 パフォーマンス

| 項目 | 値 |
|------|------|
| Dockerイメージサイズ | 約110MB |
| WASMファイルサイズ | 226MB |
| ビルド時間 | 約3分 |
| ネットワーク初期化 | 即時 |
| Node-RED起動 | 約3秒 |
| パレットロード | 約78秒 |
| **完全起動時間** | **約109秒（約2分）** |

## 🔍 学んだこと

### 試行錯誤のポイント

1. **wasmtime単体の限界**
   - `wasmtime run -S tcplisten=...` では接続できてもレスポンスが返らない
   - WASI Preview1/2の違いで `tcplisten` がcomponentモードで動作しない

2. **c2w-netの正しい使い方**
   - c2w-netはwasmtimeなどの実行ファイルではなく、**WASMファイル自体**を実行する
   - `--invoke` フラグでWASM内部のwasmtimeランタイムを起動
   - `--net=socket` 引数でネットワーク機能を有効化

3. **ポートフォワーディング**
   - `-p localhost:ホスト側:コンテナ側` の形式
   - gvisor-tap-vsockベースのネットワークスタック使用

4. **起動時間の重要性**
   - パレットノードのロードに時間がかかる（約78秒）
   - "Server now running" メッセージを確認してからアクセスする

## 📁 ファイル構成

```
c2w-demo-a/
├── README.md              # このファイル（メインドキュメント）
├── PROGRESS.md            # 開発の進捗と次のステップ
├── BLOG.md                # ブログ記事用のまとめ
├── AGENTS.md              # AI エージェント向けの指示
├── Dockerfile             # Node-RED Dockerイメージ定義
├── run-wasm-c2w.sh       # 起動スクリプト
├── node-red-test.wasm    # 生成されたWASMファイル (226MB)
└── .gitignore             # Git除外設定
```

## 🛑 停止方法

```bash
# Ctrl+C で停止、または
pkill -f c2w-net
```

## 🔧 トラブルシューティング

### "Connection reset by peer" エラー
→ Node-REDがまだ完全に起動していません。"Server now running" メッセージを待ってください（最大2分）。

### ポート1880が既に使用されている
```bash
lsof -i :1880          # 使用中のプロセスを確認
pkill -f c2w-net       # c2w-netプロセスを停止
```

### WASMファイルが見つからない
上記「詳細な構築手順」を参照して再ビルドしてください。

### GitHub Codespacesで外部アクセスできない
「PORTS」タブでポート1880を「Public」に設定してください。

## 🎯 今後の展開

- [ ] ブラウザでの実行（Service Worker + WebSocket経由）
- [ ] Cloudflare Workersへのデプロイ
- [ ] パフォーマンス最適化（起動時間短縮、サイズ削減）
- [ ] 永続化ストレージの設定（OPFS/IndexedDB）
- [ ] Functionノードの実装
- [ ] HTTPノードの実装

## 🔗 関連リンク

- [container2wasm](https://github.com/ktock/container2wasm) - Docker to WASM converter
- [Node-RED](https://nodered.org/) - Flow-based programming tool
- [wasmtime](https://wasmtime.dev/) - WebAssembly runtime
- [gvisor-tap-vsock](https://github.com/containers/gvisor-tap-vsock) - Network stack for containers

---

📅 作成: 2025-01-07  
🔬 検証環境: GitHub Codespaces / Linux
