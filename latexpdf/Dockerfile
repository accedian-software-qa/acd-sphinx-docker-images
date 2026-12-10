FROM artifactory.devhub-cloud.cisco.com/sto-ccc-docker-local/hardened_ubuntu:24.04-2026.12.10@sha256:e0c6941692f5da2f0047043a62b2b0f0c78859e15755b0600fba50f21524b7c9

LABEL org.opencontainers.image.authors = "Sphinx Team <https://www.sphinx-doc.org/>"
LABEL org.opencontainers.image.documentation = "https://sphinx-doc.org/"
LABEL org.opencontainers.image.source = "https://github.com/sphinx-doc/sphinx-docker-images"
LABEL org.opencontainers.image.version = "7.1.2"
LABEL org.opencontainers.image.licenses = "BSD-2-Clause"
LABEL org.opencontainers.image.description = "LaTeX container image for Sphinx"

WORKDIR /docs
RUN apt-get update \
 && apt-get install --no-install-recommends --yes \
      python3 \
      python3-pip \
      python3-venv \
      graphviz \
      imagemagick \
      make \
      \
      latexmk \
      lmodern \
      fonts-freefont-otf \
      texlive-latex-recommended \
      texlive-latex-extra \
      texlive-fonts-recommended \
      texlive-fonts-extra \
      texlive-lang-cjk \
      texlive-lang-chinese \
      texlive-lang-japanese \
      texlive-luatex \
      texlive-xetex \
      xindy \
      tex-gyre \
 && apt-get autoremove \
 && apt-get clean \
 && rm -rf /var/lib/apt/lists/* \
 && python3 -m venv /opt/venv

ENV VIRTUAL_ENV=/opt/venv
ENV PATH="/opt/venv/bin:$PATH"

RUN python3 -m pip install --no-cache-dir --upgrade pip \
 && python3 -m pip install --no-cache-dir Sphinx==7.1.2 Pillow

CMD ["sphinx-build", "-M", "latexpdf", ".", "_build"]
