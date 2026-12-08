# Demo: slug.go → Pascal

```sh
pascal-anything analyze .
pascal-anything bridge . slug.go
pascal-anything record pascal/slug_pas --inputs inputs.jsonl
# implement port + harness dispatch
pascal-anything build pascal/slug_pas
pascal-anything gate pascal/slug_pas
```
