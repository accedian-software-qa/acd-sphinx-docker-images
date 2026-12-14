=========================
Docker Images for Sphinx_
=========================

Images
======

- ``sphinx`` -- Main Sphinx image at
  ``artifactory.devhub-cloud.cisco.com/acc-software-qa-docker/sphinx``
- ``sphinx-latexpdf`` --
  Image for LaTeX at
  ``artifactory.devhub-cloud.cisco.com/acc-software-qa-docker/sphinx-latexpdf``
- ``sphinx-ci`` -- CI image at
  ``artifactory.devhub-cloud.cisco.com/acc-software-qa-docker/sphinx-ci``

.. note:: The ``sphinx-latexpdf`` container contains TeXLive images,
          meaning it is very large (over 2GiB).

Usage
=====

Create a Sphinx project:

.. code:: bash

   $ docker run -it --rm -v /path/to/document:/docs artifactory.devhub-cloud.cisco.com/acc-software-qa-docker/sphinx:<tag> sphinx-quickstart

Build HTML document:

.. code:: bash

   $ docker run --rm -v /path/to/document:/docs artifactory.devhub-cloud.cisco.com/acc-software-qa-docker/sphinx:<tag> sphinx-build -M html . _build

Build EPUB document:

.. code:: bash

   $ docker run --rm -v /path/to/document:/docs artifactory.devhub-cloud.cisco.com/acc-software-qa-docker/sphinx:<tag> sphinx-build -M epub . _build

Build PDF document:

.. code:: bash

   $ docker run --rm -v /path/to/document:/docs artifactory.devhub-cloud.cisco.com/acc-software-qa-docker/sphinx-latexpdf:<tag> sphinx-build -M latexpdf . _build

Tips
====

To install additional dependencies, use the Artifactory ``sphinx`` image as a base image:

.. code:: dockerfile

   # in your Dockerfile
   FROM artifactory.devhub-cloud.cisco.com/acc-software-qa-docker/sphinx:<tag>

   WORKDIR /docs
   ADD requirements.txt /docs
   RUN python3 -m pip install -r requirements.txt

Sphinx CI Docker Image
======================

The Docker image used for testing Sphinx_ in continuous integration is defined
in the ``ci`` directory.

Publishing and releasing
========================

Log in to Artifactory with ``docker login artifactory.devhub-cloud.cisco.com``.
For an official release, run ``./release_script.sh`` from a clean local
``main`` checkout that matches ``origin/main``. The script takes no arguments,
automatically selects the next safe container image version, publishes all three
images, verifies their digests, and pushes an annotated Git tag named for that
version (for example, ``1.1.0``). The Git tag points to the released ``main``
commit. Existing ``0.x`` image releases remain unchanged; the first release after
the ``0.x`` series is ``1.0.0``, unless a ``1.x`` image release already exists.

The image release version is independent of the Sphinx package version embedded
in these Dockerfiles; for example, ``7.1.2-hardened.1`` records a rebuild of
Sphinx 7.1.2 on the hardened bases.
.. _Sphinx: http://www.sphinx-doc.org/
