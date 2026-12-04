using System.Data.Common;
using System.Net;

namespace Verademo.Commands
{
    public class RemoveAccountCommand : BlabberCommandBase, IBlabberCommand
    {
        public RemoveAccountCommand(DbConnection connect)
        {
            this.connect = connect;
        }

        public void Execute(string blabberUsername)
        {
            var sqlQuery = "DELETE FROM listeners WHERE blabber=@Username OR listener=@Username;";
            logger.Info(sqlQuery);
            DbCommand action;
            action = connect.CreateCommand();
            action.CommandText = sqlQuery;

            var parameter = action.CreateParameter();
            parameter.ParameterName = "@Username";
            parameter.Value = blabberUsername;
            action.Parameters.Add(parameter);

            action.ExecuteNonQuery();

            sqlQuery = "SELECT blab_name FROM users WHERE username = @Username";
            var sqlStatement = connect.CreateCommand();
            sqlStatement.CommandText = sqlQuery;

            var selectParameter = sqlStatement.CreateParameter();
            selectParameter.ParameterName = "@Username";
            selectParameter.Value = blabberUsername;
            sqlStatement.Parameters.Add(selectParameter);

            logger.Info(WebUtility.UrlEncode(sqlQuery));
            var result = sqlStatement.ExecuteScalar();

            /* START BAD CODE */
            var removeEvent = "Removed account for blabber " + result;
            sqlQuery = "INSERT INTO users_history (blabber, event) VALUES (@Blabber, @Event)";

            sqlStatement = connect.CreateCommand();
            sqlStatement.CommandText = sqlQuery;

            var blabberParameter = sqlStatement.CreateParameter();
            blabberParameter.ParameterName = "@Blabber";
            blabberParameter.Value = blabberUsername;
            sqlStatement.Parameters.Add(blabberParameter);

            var eventParameter = sqlStatement.CreateParameter();
            eventParameter.ParameterName = "@Event";
            eventParameter.Value = removeEvent;
            sqlStatement.Parameters.Add(eventParameter);

            logger.Info(WebUtility.UrlEncode(sqlQuery));
            sqlStatement.ExecuteNonQuery();

            sqlQuery = "DELETE FROM users WHERE username = @Username";

            sqlStatement = connect.CreateCommand();
            sqlStatement.CommandText = sqlQuery;

            var deleteParameter = sqlStatement.CreateParameter();
            deleteParameter.ParameterName = "@Username";
            deleteParameter.Value = blabberUsername;
            sqlStatement.Parameters.Add(deleteParameter);

            logger.Info(WebUtility.UrlEncode(sqlQuery));
            sqlStatement.ExecuteNonQuery();
            /* END BAD CODE */
        }
    }
}