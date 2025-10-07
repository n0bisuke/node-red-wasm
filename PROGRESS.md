# 開発進捗レポート

Node-RED WASM Container Demo プロジェクトの開発進捗と今後の計画をまとめたドキュメントです。

## 📅 開発履歴

### Phase 0: 調査と実験（完了）

**期間:** 2025-01-07  
**目標:** DockerコンテナをWASMに変換し、基本動作を確認する

#### 完了した項目

✅ container2wasmの調査と動作検証  
✅ Node-RED Dockerイメージの準備（v1.0.0-minimal）  
✅ c2wによるWASM変換（226MB）  
✅ c2w-netによるネットワークアクセスの実現  
✅ localhost:1880でのHTTPアクセス確認  
✅ Node-RED UI、REST APIの動作確認  
✅ GitHub Codespacesでの外部公開対応  
✅ ドキュメント整備（README, BLOG, PROGRESS, AGENTS）

#### 成果物

- `Dockerfile`: シンプルなNode-REDイメージ定義
- `node-red-test.wasm`: 変換済みWASMファイル（226MB）
- `run-wasm-c2w.sh`: 起動スクリプト
- ドキュメント一式

#### 学んだこと

1. **c2w-netの使い方**
   - `--invoke` フラグでWASMを直接実行
   - `-p` オプションでポートマッピング
   - `--net=socket` でネットワーク有効化

2. **起動時間の重要性**
   - パレットロードに約78秒かかる
   - 完全起動まで約109秒（約2分）
   - アクセスは"Server now running"メッセージを確認してから

3. **wasmtimeの限界**
   - 単体ではHTTPレスポンスが返らない
   - c2w-netのネットワークスタックが必須

4. **外部公開の容易さ**
   - GitHub Codespacesのポート転送で簡単に外部公開
   - 開発環境の共有やデモに便利

#### 課題と制約

- WASMファイルサイズが大きい（226MB）
- 起動時間が長い（約2分）
- 永続化ストレージ未対応
- ブラウザ環境での実行未対応

---

## 🎯 現在のステータス

### 動作確認済み

| 機能 | ステータス | 備考 |
|------|-----------|------|
| Dockerビルド | ✅ 完了 | linux/amd64プラットフォーム |
| WASM変換 | ✅ 完了 | 約3分、226MB |
| c2w-net起動 | ✅ 完了 | ポート1880 |
| Node-RED UI | ✅ 動作 | localhost:1880 |
| Flows API | ✅ 動作 | GET/POST対応 |
| Settings API | ✅ 動作 | 設定取得可能 |
| 外部公開 | ✅ 可能 | Codespacesで確認 |

### 未実装・未検証

| 機能 | ステータス | 優先度 |
|------|-----------|--------|
| ブラウザ実行 | ⬜ 未着手 | 高 |
| Service Worker統合 | ⬜ 未着手 | 高 |
| 永続化ストレージ | ⬜ 未着手 | 中 |
| Cloudflare Workers | ⬜ 未着手 | 高 |
| パフォーマンス最適化 | ⬜ 未着手 | 中 |
| Functionノード | ⬜ 未着手 | 中 |
| HTTPノード | ⬜ 未着手 | 中 |

---

## 🚀 今後の開発計画

### Phase 1: ブラウザ対応（次のステップ）

**目標:** ブラウザ内でWASMコンテナを実行し、Node-RED UIを表示する

#### タスク

1. **Service Workerの実装**
   - [ ] SW登録とインストール
   - [ ] fetchイベントのインターセプト
   - [ ] `/ui/api/*` ルーティング
   - [ ] WASMローダの実装

2. **WebSocketによるネットワーキング**
   - [ ] WebSocket → TCPブリッジ
   - [ ] gvisor-tap-vsock との統合
   - [ ] エラーハンドリング

3. **UIの調整**
   - [ ] ブラウザ環境での動作確認
   - [ ] CSP（Content Security Policy）設定
   - [ ] WASM MIMEタイプ設定

#### 期待される成果

- ブラウザだけでNode-REDが動作
- サーバー不要のローカル開発環境
- オフラインでも動作可能

#### 技術的な課題

- WASMファイルサイズ（226MB）をどうブラウザでロードするか
- ネットワークスタックの互換性
- メモリ制約への対応

---

### Phase 2: Cloudflare Workers対応

**目標:** Cloudflare Workers環境でNode-REDを実行する

#### タスク

1. **Workers環境の調査**
   - [ ] WASMサイズ制限の確認（1MB制限への対応）
   - [ ] CPU時間制限の確認（50ms制限への対応）
   - [ ] メモリ制限の確認

2. **最適化**
   - [ ] WASMファイルの分割・遅延ロード
   - [ ] 不要なノードの削除
   - [ ] 軽量版Node-REDの検討

3. **KVストレージ統合**
   - [ ] フローの保存（KV）
   - [ ] デプロイAPIの実装（`PUT /deploy`）
   - [ ] ホットデプロイの実装

4. **HTTPハンドラ実装**
   - [ ] `fetch()` ハンドラ
   - [ ] `/api/*` ルーティング
   - [ ] http-in/http-out ノードの実装

#### 期待される成果

- Cloudflare Workers上でNode-REDが動作
- グローバルエッジでの低レイテンシ実行
- KVによるフローの永続化

#### 技術的な課題

- 1MB制限をどうクリアするか（おそらく無理→代替案検討）
- CPU時間50ms制限内での処理
- 同期処理のみの制約

---

### Phase 3: Node-REDサブセットの実装

**目標:** Edge環境ネイティブな軽量Node-REDを実装

#### タスク

1. **コアノードの実装**
   - [ ] Injectノード（手動トリガ、タイマー）
   - [ ] Debugノード（デバッグパネル出力）
   - [ ] Functionノード（同期JavaScript）
   - [ ] HTTPノード（http-in/http-out）

2. **フローエンジン**
   - [ ] 直列実行エンジン
   - [ ] メッセージルーティング
   - [ ] エラーハンドリング

3. **UI実装**
   - [ ] フローエディタ（最小構成）
   - [ ] デバッグパネル
   - [ ] デプロイボタン

4. **永続化**
   - [ ] IndexedDB（ブラウザ）
   - [ ] KV（Workers）
   - [ ] OPFS（ファイルシステム）

#### 期待される成果

- サイズ最適化されたEdge用Node-RED
- 起動時間の大幅短縮（数秒以内）
- ブラウザ/Workers両対応

---

## 📊 パフォーマンス目標

### 現状（Phase 0）

| 指標 | 現状値 | 備考 |
|------|--------|------|
| WASMサイズ | 226MB | ネットワークスタック込み |
| ビルド時間 | 約3分 | Docker → WASM変換 |
| 起動時間 | 約109秒 | パレットロード含む |
| メモリ使用量 | 未測定 | - |

### 目標（Phase 3）

| 指標 | 目標値 | 削減率 |
|------|--------|--------|
| WASMサイズ | < 10MB | 95%削減 |
| ビルド時間 | < 10秒 | 95%削減 |
| 起動時間 | < 3秒 | 97%削減 |
| メモリ使用量 | < 50MB | - |

### 最適化アプローチ

1. **不要な機能の削除**
   - 使わないノードの除外
   - minimalビルド
   - 依存ライブラリの最小化

2. **遅延ロード**
   - コアのみを先にロード
   - ノードは必要に応じて動的ロード

3. **カスタムビルド**
   - Node-REDを改造
   - Edge専用サブセットの実装

---

## 🔄 技術的な決定事項

### 採用した技術

1. **container2wasm (c2w)**
   - 理由: Dockerイメージをそのまま変換できる
   - 利点: 既存資産を活用可能
   - 欠点: ファイルサイズが大きい

2. **c2w-net**
   - 理由: ネットワークアクセスに必須
   - 利点: ポートフォワーディングが簡単
   - 欠点: 起動時間がかかる

3. **Node-RED v1.0.0**
   - 理由: 軽量版が利用可能
   - 利点: 安定版、ドキュメント充実
   - 欠点: 古いバージョン（最新はv3.x）

### 今後検討する技術

1. **Wasm Component Model**
   - WASI Preview2対応
   - モジュール化された構造

2. **CloudflareのWinter CG Runtime**
   - Workers専用ランタイム
   - 標準Web API対応

3. **カスタムNode-RED実装**
   - ゼロからの実装
   - Edge特化の設計

---

## 🐛 既知の問題

### 問題1: 起動時間が長い

**現象:** 完全起動まで約2分かかる  
**原因:** パレットノードのロード（約78秒）  
**回避策:** "Server now running" メッセージを待つ  
**解決予定:** Phase 3で軽量化

### 問題2: WASMファイルが大きい

**現象:** 226MBのファイルサイズ  
**原因:** ネットワークスタック、wasmtimeランタイム込み  
**回避策:** 現状なし  
**解決予定:** Phase 3でカスタム実装

### 問題3: 永続化未対応

**現象:** 再起動でフローが消える  
**原因:** メモリ内のみで動作  
**回避策:** 現状なし  
**解決予定:** Phase 2/3で実装

### 問題4: ブラウザ未対応

**現象:** ブラウザでは動作しない  
**原因:** Service Worker未実装  
**回避策:** ローカル環境で実行  
**解決予定:** Phase 1で実装

---

## 📝 次のアクション

### 最優先タスク（今週）

1. [ ] Service Workerの基本実装
2. [ ] ブラウザでのWASMローダ実装
3. [ ] 簡単なHTTPインターセプトの確認

### 中優先タスク（今月）

4. [ ] WebSocketブリッジの実装
5. [ ] ブラウザでのNode-RED起動確認
6. [ ] パフォーマンス測定

### 低優先タスク（長期）

7. [ ] Cloudflare Workers環境の調査
8. [ ] 軽量版Node-REDの設計
9. [ ] カスタム実装の開始

---

## 🤝 コントリビューション

### 協力者募集中

特に以下の分野で協力者を募集しています：

- **WebAssemblyの最適化**: ファイルサイズ削減、起動時間短縮
- **Cloudflare Workersの知見**: Workers環境での実装経験
- **Node-RED内部**: コアエンジンの理解、カスタマイズ
- **ブラウザAPI**: Service Worker、WebSocket、OPFS

### 参加方法

1. Issueで議論に参加
2. Pull Requestで機能追加
3. ドキュメントの改善

---

## 📚 参考資料

### 公式ドキュメント

- [container2wasm](https://github.com/ktock/container2wasm)
- [Node-RED](https://nodered.org/docs/)
- [wasmtime](https://docs.wasmtime.dev/)
- [Cloudflare Workers](https://developers.cloudflare.com/workers/)

### 関連プロジェクト

- [wasm-workers-server](https://github.com/vmware-labs/wasm-workers-server)
- [lunatic](https://github.com/lunatic-solutions/lunatic)
- [spin](https://github.com/fermyon/spin)

---

📅 最終更新: 2025-01-07  
👤 メンテナー: プロジェクトチーム
