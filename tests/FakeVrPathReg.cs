using System;
using System.Collections;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;
using System.Web.Script.Serialization;

internal static class FakeVrPathReg
{
    private static int Main(string[] args)
    {
        if (args.Length != 2 || (args[0] != "adddriver" && args[0] != "removedriver"))
        {
            return 2;
        }

        string registryPath = Path.Combine(
            Environment.GetEnvironmentVariable("LOCALAPPDATA"), "openvr", "openvrpaths.vrpath");
        var serializer = new JavaScriptSerializer();
        var registry = serializer.Deserialize<Dictionary<string, object>>(File.ReadAllText(registryPath));
        var drivers = ((IEnumerable)registry["external_drivers"]).Cast<string>().ToList();
        string failure = Environment.GetEnvironmentVariable("LHSYNC_TEST_REGISTRATION_FAILURE");

        if (args[0] == "adddriver")
        {
            if (failure == "reject")
            {
                return 17;
            }
            if (drivers.Contains(args[1], StringComparer.OrdinalIgnoreCase))
            {
                return 3;
            }
            drivers.Add(args[1]);
        }
        else if (drivers.RemoveAll(path => StringComparer.OrdinalIgnoreCase.Equals(path, args[1])) == 0)
        {
            return 4;
        }

        registry["external_drivers"] = drivers;
        File.WriteAllText(registryPath, serializer.Serialize(registry), new UTF8Encoding(false));
        return args[0] == "adddriver" && failure == "partial" ? 18 : 0;
    }
}
