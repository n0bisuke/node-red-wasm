# DockerコンテナをWebAssemblyに変換してNode-REDを動かしてみた

## はじめに

Node-REDをWebAssembly（WASM）で動かせたら面白いのではないか？そんな発想から始まった実験の記録です。最終的にはCloudflare Workersなどのエッジ環境でNode-REDを動かすことを目指していますが、まずは第一歩として、DockerコンテナをWASMに変換し、ローカル環境で動作させることに成功しました。

## TL;DR（要約）

- container2wasm（c2w）を使ってNode-RED DockerイメージをWASMに変換
- c2w-netでネットワークアクセスを実現
- localhost:1880でNode-RED UIとAPIが動作
- 起動時間は約2分、WASMサイズは226MB

## なぜWASMでNode-REDを動かすのか

### モチベーション

1. **エッジ環境での実行**: Cloudflare WorkersやDeno DeployでNode-REDのような仕組みが動けば、サーバーレスで低レイテンシなフローベース開発が可能
2. **ポータビリティ**: WASMなら環境に依存せず、ブラウザでもサーバーでも同じコードが動く
3. **セキュリティ**: WASMのサンドボックス環境で安全にコードを実行
4. **技術的好奇心**: DockerコンテナをWASMに変換する技術が実用的か試したい

## 使用した技術

### container2wasm（c2w）

[container2wasm](https://github.com/ktock/container2wasm)は、DockerコンテナイメージをそのままWebAssemblyに変換できるツールです。内部的にはgvisor-tap-vsockを使ってネットワークスタックもバンドルし、コンテナ内のアプリケーションがほぼそのまま動作します。

**主な特徴:**
- Dockerイメージを直接WASM化
- ネットワークスタックの自動バンドル
- wasmtimeランタイムを内包
- ポートフォワーディング対応

### Node-RED

今回使用したのは[Node-RED v1.0.0](https://nodered.org/)です。比較的軽量なバージョンを選び、minimal版のDockerイメージをベースにしました。

## 実装の流れ

### ステップ1: シンプルなDockerイメージを作成

まずは余計な機能を削ぎ落としたシンプルなNode-RED Dockerイメージを用意しました。

```dockerfile
FROM nodered/node-red:1.0.0-10-minimal

USER root

# シンプルな起動スクリプト（デバッグ用）
RUN echo '#!/bin/sh' > /usr/local/bin/start.sh && \
    echo 'echo "=== Starting Node-RED on port 1880 ==="' >> /usr/local/bin/start.sh && \
    echo 'cd /usr/src/node-red' >> /usr/local/bin/start.sh && \
    echo 'exec npm start -- --userDir /data' >> /usr/local/bin/start.sh && \
    chmod +x /usr/local/bin/start.sh

USER node-red
EXPOSE 1880
ENTRYPOINT []
CMD ["/usr/local/bin/start.sh"]
```

ポイント:
- `nodered/node-red:1.0.0-10-minimal` を使用（軽量）
- ngrokなどのトンネリングツールは不要（c2w-netがネットワークを処理）
- ポート1880でNode-REDを起動

### ステップ2: WASMに変換

container2wasmの`c2w`コマンドでDockerイメージをWASMに変換します。

```bash
docker build --platform linux/amd64 -f Dockerfile -t node-red-test:latest .

/path/to/c2w node-red-test:latest node-red-test.wasm
```

**結果:**
- 元のDockerイメージ: 約110MB
- 生成されたWASM: 226MB
- 変換時間: 約3分

WASMファイルが大きくなるのは、ネットワークスタック（gvisor-tap-vsock）やwasmtimeランタイムが含まれているためです。

### ステップ3: c2w-netで起動

ここが最も試行錯誤したポイントです。単純に`wasmtime run`するだけではネットワークアクセスができません。c2w-netを使うことで、ホストとWASMコンテナ間のポートフォワーディングが実現します。

```bash
/path/to/c2w-net \
  --invoke \
  -p localhost:1880:1880 \
  node-red-test.wasm \
  --net=socket
```

**重要なポイント:**

1. `--invoke` フラグ: c2w-netがWASMファイルを直接実行する
2. `-p localhost:1880:1880`: ホストのポート1880をコンテナのポート1880にマッピング
3. `--net=socket`: WASMコンテナ内でネットワークを有効化

### ステップ4: 起動とアクセス

起動スクリプトを実行すると、約2分でNode-REDが完全に起動します。

```bash
./run-wasm-c2w.sh
```

起動ログ:
```
=== Starting Node-RED WASM with c2w-net ===
Port: localhost:1880 will be forwarded to container:1880

waiting for NW initialization
7 Oct 15:20:48 - [info] Welcome to Node-RED
7 Oct 15:20:51 - [info] Node-RED version: v1.0.0
7 Oct 15:20:51 - [info] Node.js  version: v10.16.3
7 Oct 15:21:17 - [info] Loading palette nodes
7 Oct 15:22:35 - [info] Settings file  : /data/settings.js
7 Oct 15:22:36 - [info] Starting flows
7 Oct 15:22:37 - [info] Server now running at http://127.0.0.1:1880/
```

アクセステスト:
```bash
# UI HTML取得
curl http://localhost:1880/

# Flows API（空のフロー配列）
curl http://localhost:1880/flows
# => []

# Settings API
curl http://localhost:1880/settings
# => {"httpNodeRoot":"/","version":"1.0.0",...}
```

✅ すべて正常に動作！

## 試行錯誤と学び

### wasmtimeだけでは不十分だった

最初は`wasmtime run -S tcplisten=127.0.0.1:1880`のように、wasmtime単体でネットワークを有効にしようとしました。接続は確立されるものの、HTTPレスポンスが返らず `Connection reset by peer` エラーが発生。

**原因:**
- WASI Preview1とPreview2の違い
- `tcplisten` ソケットがcomponentモードで正しく動作しない
- ネットワークスタックの初期化が不完全

### c2w-netの使い方を理解するのに時間がかかった

ドキュメントを読んでも、実際の使い方がピンと来ませんでした。重要だったのは：

1. **c2w-netはWASMファイルを直接実行する** - `wasmtime run`のような外部ランタイムを指定するのではなく、WASMファイル自体がwasmtimeを内包している
2. **`--invoke`フラグが必須** - これでWASM内部の実行環境が起動する
3. **引数の順番が重要** - `c2w-net [options] wasm-file [wasm-args]` の順序を守る

### 起動時間の長さ

WASM環境でのNode-RED起動は約2分かかります。特にパレットノードのロード（約78秒）が時間を要します。

**最適化の余地:**
- 不要なノードを削除
- minimalではなくカスタムビルド
- 遅延ロードの検討

ただし、一度起動してしまえば動作は安定しており、APIレスポンスも問題ありません。

## パフォーマンス測定

| 指標 | 値 |
|------|------|
| Dockerイメージ | 110MB |
| WASMファイル | 226MB |
| ビルド時間 | 約3分 |
| 起動時間 | 約109秒（約2分） |
| メモリ使用量 | 未測定 |

起動時間の内訳:
- ネットワーク初期化: 即時
- Node.js起動: 約3秒
- パレットロード: 約78秒
- フロー起動: 約1秒

## GitHub Codespacesでの外部公開

ローカルだけでなく、GitHub Codespacesでも動作確認しました。Codespacesのポート転送機能を使えば、簡単に外部からアクセスできます。

**手順:**
1. VSCodeの「PORTS」タブを開く
2. ポート1880を「Public」に設定
3. 表示されるURL（例: `https://xxx-1880.app.github.dev/`）をブラウザで開く
4. Node-RED UIが表示される！

これにより、開発環境を他の人と共有したり、デモを見せたりするのが簡単になりました。

## 今後の展開

### 短期目標

1. **ブラウザでの実行**: Service Workerを使ってブラウザ内でWASMを実行
2. **WebSocketによるネットワーキング**: ブラウザ環境でもネットワーク通信を可能に
3. **永続化**: IndexedDBやOPFSでフローの保存

### 中期目標

4. **Cloudflare Workersへのデプロイ**: KVストレージと連携
5. **Functionノードの実装**: JavaScriptコードの動的実行
6. **HTTPノードの実装**: REST APIエンドポイントの作成

### 長期目標

7. **パフォーマンス最適化**: 起動時間の短縮、サイズ削減
8. **エッジネイティブなNode-REDサブセット**: 本格的なEdge Node-REDの実装

## 技術スタック図

```
┌─────────────────────────────────────┐
│  ユーザー（ブラウザ / curl）         │
│  http://localhost:1880               │
└──────────────┬──────────────────────┘
               │
┌──────────────▼──────────────────────┐
│  c2w-net                            │
│  - ポートフォワーディング           │
│  - gvisor-tap-vsock                 │
└──────────────┬──────────────────────┘
               │
┌──────────────▼──────────────────────┐
│  wasmtime (WASI Runtime)            │
│  - WebAssembly実行                  │
└──────────────┬──────────────────────┘
               │
┌──────────────▼──────────────────────┐
│  Node-RED v1.0.0 (WASM化済み)       │
│  - Node.js v10.16.3                 │
│  - Express Server                   │
│  - フローエンジン                   │
└─────────────────────────────────────┘
```

## まとめ

container2wasmを使うことで、既存のDockerコンテナをそのままWASMに変換し、動作させることができました。Node-REDのような複雑なアプリケーションでも、ネットワークアクセスを含めて正常に動作します。

**成功のポイント:**
- c2w-netの正しい使い方を理解する
- 起動時間を考慮した設計
- シンプルな構成から始める

**課題:**
- WASMファイルサイズの大きさ（226MB）
- 起動時間の長さ（約2分）
- ブラウザ環境への対応

今後はこれをベースに、ブラウザやCloudflare Workersでの実行、さらにはEdgeネイティブなNode-REDサブセットの実装に挑戦していきます。

## 参考リンク

- [container2wasm GitHub](https://github.com/ktock/container2wasm)
- [Node-RED公式サイト](https://nodered.org/)
- [wasmtime公式サイト](https://wasmtime.dev/)
- [プロジェクトリポジトリ](https://github.com/your-org/node-red-edge/tree/main/tools/c2w-demo-a)

---

📅 公開日: 2025-01-07  
✍️ 著者: プロジェクトチーム  
🏷️ タグ: WebAssembly, Docker, Node-RED, container2wasm, Edge Computing
