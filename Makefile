DOCKER_REPO_NAME ?= artifactory.devhub-cloud.cisco.com/acc-software-qa-docker
DOCKER_VER ?= dev
PLATFORMS ?= linux/amd64,linux/arm64/v8
IMAGE_PREFIX := $(patsubst %/,%,$(DOCKER_REPO_NAME))

.PHONY: sphinx sphinx-latexpdf sphinx-ci publish clean

sphinx:
	docker buildx build --platform $(PLATFORMS) --push -f base/Dockerfile -t $(IMAGE_PREFIX)/sphinx:$(DOCKER_VER) .

sphinx-latexpdf:
	docker buildx build --platform $(PLATFORMS) --push -f latexpdf/Dockerfile -t $(IMAGE_PREFIX)/sphinx-latexpdf:$(DOCKER_VER) .

sphinx-ci:
	docker buildx build --platform $(PLATFORMS) --push -f ci/Dockerfile -t $(IMAGE_PREFIX)/sphinx-ci:$(DOCKER_VER) .

publish: sphinx sphinx-latexpdf sphinx-ci

clean:
	@echo "Nothing to clean."
