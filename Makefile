.PHONY: bucket
bucket: ## Create/harden the S3 bucket (OPS-11)
	./infra/s3/make_bucket.sh
