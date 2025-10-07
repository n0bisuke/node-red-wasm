
## プロジェクト目標

Node-REDをWebAssembly化し、Edge環境（ブラウザ、Cloudflare Workers）で動作させるNode-REDサブセットを実装する。

### 達成済み（Phase 0）

✅ DockerコンテナをWASM化（container2wasm使用）  
✅ c2w-netでネットワークアクセス実現  
✅ localhost:1880でNode-RED動作確認  
✅ GitHub Codespacesで外部公開対応  
✅ ドキュメント整備完了

### 次のステップ（Phase 1-3）

- Phase 1: ブラウザ対応（Service Worker + WebSocket）
- Phase 2: Cloudflare Workers対応（KV統合）
- Phase 3: Edge専用Node-REDサブセット実装

## 現在の構成

### ファイル構成

```
c2w-demo-a/
├── README.md              # メインドキュメント（技術詳細）
├── PROGRESS.md            # 開発進捗と今後の計画
├── BLOG.md                # ブログ記事用まとめ
├── AGENTS.md              # このファイル（AI向け指示）
├── Dockerfile             # Node-RED Dockerイメージ
├── run-wasm-c2w.sh       # 起動スクリプト
├── node-red-test.wasm    # WASMファイル (226MB)
└── .gitignore             # Git除外設定
```

### 技術スタック

- **container2wasm (c2w)**: Docker → WASM変換
- **c2w-net**: ネットワークスタック + ポートフォワーディング
- **wasmtime**: WASI ランタイム（WASM内蔵）
- **Node-RED v1.0.0**: minimal版、Node.js v10.16.3

## コマンドリファレンス

### Dockerビルド

```bash
docker build --platform linux/amd64 -f Dockerfile -t node-red-test:latest .
```

### WASM変換

```bash
/workspaces/node-red-edge/tools/container2wasm/out/c2w \
  node-red-test:latest \
  node-red-test.wasm
```

### 起動（推奨）

```bash
./run-wasm-c2w.sh
```

または手動で：

```bash
/workspaces/node-red-edge/tools/container2wasm/out/c2w-net \
  --invoke \
  -p localhost:1880:1880 \
  node-red-test.wasm \
  --net=socket
```

### アクセステスト

```bash
curl http://localhost:1880/           # UI HTML
curl http://localhost:1880/flows      # Flows API
curl http://localhost:1880/settings   # Settings API
```

## AI エージェント向け指示

### ドキュメント管理ルール

1. **README.md**: 確定した技術情報とクイックスタート
2. **PROGRESS.md**: 開発履歴、現状、今後の計画
3. **BLOG.md**: 外部公開用のまとめ記事
4. **AGENTS.md**: このファイル（AIへの指示とコンテキスト）

### ドキュメント更新時の注意

- 新しい成果は**PROGRESS.md**に追記
- 確定した技術詳細は**README.md**に反映
- ブログ用のストーリーは**BLOG.md**に記載
- AI向けのコンテキストは**AGENTS.md**に記載

### コード変更時の注意

1. **最小限の変更**: 動作している部分は触らない
2. **段階的実装**: Phase 1 → 2 → 3 の順序を守る
3. **ドキュメント同期**: コード変更時は必ずドキュメントも更新
4. **テスト実施**: 変更後は必ず動作確認

### 重要な技術的知見

1. **c2w-netの使い方**
   - `--invoke` フラグが必須（WASMを直接実行）
   - `-p localhost:ホスト:コンテナ` でポートマッピング
   - WASMに `--net=socket` 引数を渡す

2. **起動時間**
   - 完全起動まで約2分（109秒）かかる
   - パレットロードが約78秒
   - "Server now running" メッセージを待つこと

3. **wasmtimeの限界**
   - 単体では`tcplisten`が動作しない
   - c2w-netのネットワークスタックが必須

4. **ファイルサイズ**
   - 現状226MB（ネットワークスタック込み）
   - Phase 3で大幅削減予定（目標: < 10MB）

### 次に実装すべき機能（優先順）

1. **Service Worker実装**（Phase 1）
   - fetchイベントのインターセプト
   - WASMローダ
   - `/ui/api/*` ルーティング

2. **WebSocketブリッジ**（Phase 1）
   - ブラウザ ↔ WASM間通信
   - gvisor-tap-vsock統合

3. **永続化ストレージ**（Phase 2）
   - IndexedDB（ブラウザ）
   - KV（Cloudflare Workers）

### 避けるべきこと

- ❌ 動作しているDockerfile/WASMを無闇に変更
- ❌ c2w-netの使い方を勝手に変更
- ❌ Phase順序を飛ばして実装
- ❌ ドキュメントを更新せずにコード変更
- ❌ テストなしでのコミット

### 参考リンク

- [container2wasm](https://github.com/ktock/container2wasm)
- [Node-RED Docs](https://nodered.org/docs/)
- [wasmtime Docs](https://docs.wasmtime.dev/)
- [Cloudflare Workers Docs](https://developers.cloudflare.com/workers/)
- [WASI Preview 2](https://github.com/WebAssembly/WASI/blob/main/preview2/)

---

📅 最終更新: 2025-01-07  
📝 ステータス: Phase 0 完了、Phase 1 準備中