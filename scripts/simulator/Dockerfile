FROM hexpm/elixir@sha256:94157a01ad1a93a419cd9824df3b8dcc6af35afba3e6b57467a87b540968f449
COPY peer.exs /simulator/peer.exs
ENV ERL_FLAGS="+S 2:2 +SDcpu 1 +SDio 1"
USER 65532:65532
WORKDIR /tmp
ENTRYPOINT ["elixir", "/simulator/peer.exs"]
