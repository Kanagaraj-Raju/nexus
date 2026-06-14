# Slide deck — Nexus Repository: Enterprise GitOps demo

This deck is authored in [Marp](https://marp.app/) Markdown. It exports cleanly to **PPTX**, **PDF**, and **HTML** without any of the lock-in of a PowerPoint binary.

## How to convert to PowerPoint

Install the Marp CLI once:

```bash
npm install -g @marp-team/marp-cli
```

Then from this folder:

```bash
# Standard PPTX (most compatible)
marp nexus-presentation.md --pptx --allow-local-files -o nexus-presentation.pptx

# Editable PPTX (each shape becomes an editable element where possible)
marp nexus-presentation.md --pptx-editable --allow-local-files -o nexus-presentation-editable.pptx

# Or a polished HTML / PDF version
marp nexus-presentation.md --html -o nexus-presentation.html
marp nexus-presentation.md --pdf  -o nexus-presentation.pdf
```

Speaker notes appear in the PPTX notes pane and in Marp's presenter mode (`P` key).

## Alternative: keep it as Markdown

You can also present directly from VS Code with the **Marp for VS Code** extension — no conversion required. That is often the cleanest path for an engineering audience because the deck stays in Git alongside the rest of this package.

## Deck structure (18 slides)

1. Title
2. Why we're here / the problem
3. What Nexus Repository is
4. Business value & ROI
5. Git vs Nexus
6. Repository types (hosted / proxy / group)
7. Logical architecture
8. Production-grade architecture
9. Installation strategy comparison
10. GitOps deployment model
11. Repository structure (infra-gitops + app-team-repo)
12. CI/CD integration patterns
13. Artifact types supported
14. Security & governance
15. DevSecOps use cases
16. Live demo flow
17. What changes for production
18. Key takeaways + Q&A