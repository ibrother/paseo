# User-writable persistent tool & agent CLI paths under $HOME.
# Sourced by /etc/profile for login shells (sh -lc / bash -l).
case ":${PATH}:" in
  *":${HOME}/.local/share/mise/shims:"*) ;;
  *) PATH="${PATH}:${HOME}/.local/share/mise/shims" ;;
esac

case ":${PATH}:" in
  *":${HOME}/.local/bin:"*) ;;
  *) PATH="${HOME}/.local/bin:${PATH}" ;;
esac

export PATH
