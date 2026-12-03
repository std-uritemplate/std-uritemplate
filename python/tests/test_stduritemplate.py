from stduritemplate import StdUriTemplate


def test_rfc6570_example():
    assert StdUriTemplate.expand("{?x,y}", {"x": "1024", "y": "768"}) == "?x=1024&y=768"
