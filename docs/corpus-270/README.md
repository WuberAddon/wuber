# Wuber 2.7.0 Portal & Summon Chat Corpus

`portal-lines.tsv` is a labelled corpus of realistic World of Warcraft (WoW Forever) public chat lines about Mage portals, Warlock summons, Mage food/water, and look-alike chat lines, across English (`enUS`) and all 9 non-English game locales (`deDE`, `frFR`, `esES`, `esMX`, `ruRU`, `koKR`, `zhCN`, `zhTW`, `ptBR`).

## Format

Tab-separated UTF-8 file (`portal-lines.tsv`) with header:

```text
line	label	language	why
```

## Labels

- `BUYER`: A player asking for a portal or summon (for example, `"wtb port to uc"`, `"LF port from uc to org"`, `"anyone port org?"`, or `"wtb sum to dm"`).
- `SELLER`: A Mage or Warlock advertising portals or summons. **Strict rule:** a line is `SELLER` only when it carries an explicit seller sign (such as `WTS`, `selling`, `tips`, or an offered price). The bare shape `"port from X to Y"` without a seller sign is labelled `BUYER`.
- `FOOD`: A player asking for Mage conjured food or water.
- `OTHER`: Public chat that mentions portals, summons, cities, mages, warlocks, food, water, or tips, but is neither buying/selling a port or summon nor requesting Mage food/water (for example, `"the uc portal room is upstairs"`, reagent trades, raid recruitment, or travel chatter).

## Counts

Command run from the repository root:

```bash
python -c "import csv, collections; rows = list(csv.DictReader(open('docs/corpus-270/portal-lines.tsv', encoding='utf-8'), delimiter='\t')); print('Total:', len(rows)); print('Non-English:', sum(1 for r in rows if r['language'] != 'enUS')); print('By label:'); [print(f'  {k}: {v}') for k, v in sorted(collections.Counter(r['label'] for r in rows).items())]; print('By language:'); [print(f'  {k}: {v}') for k, v in sorted(collections.Counter(r['language'] for r in rows).items())]"
```

Output:

```text
Total: 362
Non-English: 90
By label:
  BUYER: 122
  FOOD: 58
  OTHER: 68
  SELLER: 114
By language:
  deDE: 10
  enUS: 272
  esES: 10
  esMX: 10
  frFR: 10
  koKR: 10
  ptBR: 10
  ruRU: 10
  zhCN: 10
  zhTW: 10
```
