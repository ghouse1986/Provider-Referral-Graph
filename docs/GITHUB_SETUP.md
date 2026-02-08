# GitHub Setup

Use this guide to publish the project to GitHub.

## Option A: Create Repo With GitHub CLI

Run from project root:

```bash
git add .
git commit -m "Initial commit: Databricks UC referral graph project"
gh repo create patient-referral-network-analysis --public --source . --remote origin --push
```

If you want private instead:

```bash
gh repo create patient-referral-network-analysis --private --source . --remote origin --push
```

## Option B: Create Repo In GitHub UI Then Push

1. Create empty repo in GitHub (do not add README/gitignore/license in UI).
2. Run:

```bash
git add .
git commit -m "Initial commit: Databricks UC referral graph project"
git remote add origin https://github.com/<your-username>/patient-referral-network-analysis.git
git branch -M main
git push -u origin main
```

## Suggested Repository Name

`patient-referral-network-analysis`
