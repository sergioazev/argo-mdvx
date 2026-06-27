# ARGO MDVx

App nativo para macOS (SwiftUI) de **media management para Avid Media Composer** —
uma reescrita do fluxo do antigo *Media Tool / MDV* do Avid, focada em escanear,
auditar e proteger a mídia de projetos de pós-produção.

Desenvolvido na [Argonautas](https://argonautas.tv) (LAB de pós-produção, Brasília-DF).

## O que faz

- **Scan de mídia Avid** — varre `Avid MediaFiles/MXF/…`, lê os bancos `.pmr`
  (`PMRParser`) e monta o inventário de clips/mídia (`AvidMediaScanner`,
  `MediaRecord`, `MediaKind`).
- **Normalização de roots** — reconhece e normaliza raízes de mídia Avid em
  volumes diferentes (`AvidRootNormalizer`, `AvidLocation`).
- **Backup / sync** — compara um workspace com seu backup, detecta diferenças e
  atualiza com segurança (`BackupComparator`, `BackupUpdater`, `BackupPreflight`,
  verificação de checksum).
- **Auditoria de storage** — relatório de ocupação e saúde do armazenamento
  (`StorageAudit`, `AuditReport`).
- **Analytics de workspace** — histórico e tendências dos jobs
  (`WorkspaceAnalyticsDatabase`).
- **Exportação CSV** (`CSVExporter`).

## Estrutura

| Alvo | Papel |
|------|-------|
| `ClipSearchCore` | biblioteca — toda a lógica de scan, parsing, backup e auditoria |
| `ARGOClipSearch` | app SwiftUI — sidebar, tabela de mídia, inspector, jobs de backup, análise de workspace |
| `Tests/ClipSearchCoreTests` | testes da Core |

## Build & run

Requisitos: macOS 14+, Swift 6 / Xcode toolchain.

```bash
swift build
swift run ARGOClipSearch
# ou:
./script/build_and_run.sh
```

## Status

Em desenvolvimento ativo. Protótipo funcional do scanner + comparação de backup;
roadmap a partir do sync de backup rumo a robustez (verificação de integridade,
relatórios, automação).

## Licença

[MIT](LICENSE) — © 2026 Sérgio Azevedo / Argonautas.
