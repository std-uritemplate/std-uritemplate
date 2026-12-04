import org.junit.jupiter.api.Test;
import io.github.stduritemplate.StdUriTemplate;

import java.util.HashMap;

import static org.junit.jupiter.api.Assertions.assertEquals;

public class StdUriTemplateTest {

    @Test
    void rfcExample() {
        HashMap<String, Object> substs = new HashMap<>();
        substs.put("x", "1024");
        substs.put("y", "768");
        assertEquals("?x=1024&y=768", StdUriTemplate.expand("{?x,y}", substs));
    }

    @Test
    void loneSurrogateKeepsNextChar() {
        HashMap<String, Object> substs = new HashMap<>();
        substs.put("v", "x\uDC00y");
        substs.put("w", "\uD800a");
        assertEquals("x%3Fy,%3Fa", StdUriTemplate.expand("{v,w}", substs));
    }

    @Test
    void floatsUseTheShortestRoundTripDigitsInPlainNotation() {
        HashMap<String, Object> substs = new HashMap<>();
        substs.put("f", 0.1f);
        substs.put("g", 1e21f);
        // Double.toString gives 2.82879384806159008E17 before Java 19
        substs.put("d", 2.82879384806159E17);
        assertEquals("0.1,1000000000000000000000,282879384806159000", StdUriTemplate.expand("{f,g,d}", substs));
    }

    @Test
    void toDebug() {
        HashMap<String, Object> substs = new HashMap();
        HashMap<String, Object> value = new HashMap();
        value.put("semi", ";");
        value.put("dot", ".");
        value.put("comma", ",");
        substs.put("keys", value);
        String result = StdUriTemplate.expand("X{.keys}", substs);
        assertEquals("X.comma,%2C,dot,.,semi,%3B", result);
    }

    @Test
    void toDebug2() {
        HashMap<String, Object> substs = new HashMap();
        substs.put("var", "value");
        String result = StdUriTemplate.expand("{/var:1,var}", substs);
        assertEquals("/v/value", result);
    }

    @Test
    void toDebug3() {
        HashMap<String, Object> substs = new HashMap();
        substs.put("undef", new HashMap());
        String result = StdUriTemplate.expand("X{.undef}", substs);
        assertEquals("X", result);
    }

    @Test
    void toDebug4() {
        HashMap<String, Object> substs = new HashMap();
        substs.put("half", "50%");
        String result = StdUriTemplate.expand("{half}", substs);
        assertEquals("50%25", result);
    }

    @Test
    void toDebug4_1() {
        HashMap<String, Object> substs = new HashMap();
        substs.put("half", "50%");
        String result = StdUriTemplate.expand("{+half}", substs);
        assertEquals("50%25", result);
    }

    @Test
    void toDebug5() {
        HashMap<String, Object> substs = new HashMap();
        substs.put("query", "PREFIX dc: <http://purl.org/dc/elements/1.1/> SELECT ?book ?who WHERE { ?book dc:creator ?who }");
        String result = StdUriTemplate.expand("/sparql{?query}", substs);
        assertEquals("/sparql?query=PREFIX%20dc%3A%20%3Chttp%3A%2F%2Fpurl.org%2Fdc%2Felements%2F1.1%2F%3E%20SELECT%20%3Fbook%20%3Fwho%20WHERE%20%7B%20%3Fbook%20dc%3Acreator%20%3Fwho%20%7D", result);
    }

    @Test
    void toDebug6() {
        HashMap<String, Object> substs = new HashMap();
        substs.put("uri", "http://example.org/?uri=http%3A%2F%2Fexample.org%2F");
        String result = StdUriTemplate.expand("/go{?uri}", substs);
        assertEquals("/go?uri=http%3A%2F%2Fexample.org%2F%3Furi%3Dhttp%253A%252F%252Fexample.org%252F", result);
    }

    @Test
    void toDebug7() {
        HashMap<String, Object> substs = new HashMap();
        substs.put("uri", "%3A%2F");
        String result = StdUriTemplate.expand("/go{?uri}", substs);
        assertEquals("/go?uri=%253A%252F", result);
    }

    @Test
    void toDebug8() {
        HashMap<String, Object> substs = new HashMap();
        substs.put("id", "admin");
        substs.put("token", "12345");
        substs.put("tab", "overview");
        HashMap<String, Object> keys = new HashMap<>();
        keys.put("key1", "val1");
        keys.put("key2", "val2");
        substs.put("keys", keys);
        String result = StdUriTemplate.expand("/user{/id}{?token,tab}{&keys*}", substs);
        assertEquals("/user/admin?token=12345&tab=overview&key1=val1&key2=val2", result);
    }

    @Test
    void toDebug9() {
        HashMap<String, Object> substs = new HashMap();
        substs.put("id", "admin");
        substs.put("token", "12345");
        substs.put("tab", "overview");
        HashMap<String, Object> keys = new HashMap<>();
        keys.put("key1", "val1");
        keys.put("key2", "val2");
        substs.put("keys", keys);
        String result = StdUriTemplate.expand("{?id,token,keys*}", substs);
        assertEquals("?id=admin&token=12345&key1=val1&key2=val2", result);
    }

}
