# Documentation of Zone Analyzer

Quarto website (R engine). The pages "Menu scripts" and "Library reference" are generated from the headers
(`@name`, `@description`, `@usage`, `@param`, `@return`, `@output`) of the `.ijm` files, so they are always
up to date with the code.

## Build

Requirements:

- [R](https://www.r-project.org) with the packages `knitr` and `rmarkdown`:
  `install.packages(c("knitr", "rmarkdown"))`
- [Quarto](https://quarto.org) 1.4 or later

From the root of the repository:

```
quarto render docs
```

The website is created in `docs/_site/` (open `docs/_site/index.html`).
To preview while editing: `quarto preview docs`.

## Publish on GitHub Pages

```
quarto publish gh-pages docs
```

## Files

| File | Content |
|---|---|
| `_quarto.yml` | configuration of the website (menu) |
| `index.qmd` | presentation, installation, images |
| `workflow.qmd` | workflow, segmenters, scripts |
| `architecture.qmd` | folders of a project, architecture of the scripts (Mermaid diagrams) |
| `menu.qmd` | scripts of the menu (generated from the headers) |
| `settings.qmd` | setting files and result tables |
| `reference.qmd` | macros of za_library (generated from the headers) |
| `citation.qmd` | references to cite |
| `R/parse_ijm.R` | R functions reading the headers of the macros |
