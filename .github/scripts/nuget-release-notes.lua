function Link(link)
  -- The changelog adds a comparison link even when a release has no notes.
  if pandoc.utils.stringify(link.content) == "Changes" and link.target:match("^https://.+/compare/") then
    return { pandoc.Str("Changes:"), pandoc.Space(), pandoc.Str(link.target) }
  end
end
